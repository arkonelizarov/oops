import AppKit
import Security
import OopsCore

/// Installs new releases from GitHub by itself. A download is used only if it is signed with the
/// same team's Developer ID, notarized by Apple and newer than this copy in both version and build number;
/// otherwise it is ignored.
@MainActor
final class Updater {
    private let repository: String
    private let team: String
    private let bundleID: String
    private let current: Build
    /// The app that an update replaces: this one, except in tests.
    private let installed: URL
    /// Tells the new copy that an update opened it, not a person.
    static let quietly = "--quietly"
    private let session: URLSession
    private var isRunning = false
    private var clearing: Task<Void, Never>?
    private var isEnabled: @MainActor () -> Bool = { false }
    private var mayRestart: @MainActor () -> Bool = { false }
    /// What the updater is doing, in a few words, or nil when there is nothing to say.
    var onNote: (String?) -> Void = { _ in }

    init(repository: String, team: String, bundleID: String = Bundle.main.bundleIdentifier ?? "",
         current: Build? = Build.current,
         installed: URL = Bundle.main.bundleURL, network: URLSessionConfiguration = Updater.network) {
        self.repository = repository
        self.team = team
        self.bundleID = bundleID
        self.current = current ?? Build(version: Version("0")!, number: 0)
        self.installed = installed
        session = URLSession(configuration: network)
    }

    /// Keeps no cache or cookies on the Mac.
    nonisolated static var network: URLSessionConfiguration {
        let settings = URLSessionConfiguration.ephemeral
        settings.httpCookieStorage = nil
        // A download that crawls must not hold up the next check for days.
        settings.timeoutIntervalForResource = 600
        return settings
    }

    /// Checks a minute after launch and then every hour, while `isEnabled` says so.
    func start(isEnabled: @escaping @MainActor () -> Bool, mayRestart: @escaping @MainActor () -> Bool) {
        allow(isEnabled: isEnabled, mayRestart: mayRestart)
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(60))
            while let self {
                await self.check()
                try? await Task.sleep(for: .seconds(3600))
            }
        }
    }

    func allow(isEnabled: @escaping @MainActor () -> Bool, mayRestart: @escaping @MainActor () -> Bool) {
        self.isEnabled = isEnabled
        self.mayRestart = mayRestart
    }

    /// Someone may have replaced the app by hand since this copy started.
    private var newest: Build { Release.build(of: installed).map { Build.newest(current, $0) } ?? current }

    var isSet: Bool { !repository.isEmpty && !team.isEmpty }
    /// Also false when macOS runs a fresh download from a read-only place.
    var canReplace: Bool { FileManager.default.isWritableFile(atPath: installed.deletingLastPathComponent().path) }
    /// One update at a time, by the app or by a program that Claude started. In the person's own folder.
    static var lock: URL { RuleStore.lock.deletingLastPathComponent().appending(path: "update.lock") }

    /// Looks for a newer release right now and installs it. `asked` is a request from Claude: it is followed even with
    /// Auto-update off, while `asked` says Claude access is still on.
    func check(asked: (@MainActor () -> Bool)? = nil) async {
        let isEnabled = asked ?? isEnabled
        guard isSet, isEnabled(), !isRunning else { return }
        isRunning = true
        defer { isRunning = false }
        clearing?.cancel()
        onNote("Checking…")
        let folder = FileManager.default.temporaryDirectory.appending(path: "Oops-update-" + UUID().uuidString)
        defer { Unpack.remove(folder) }
        do {
            let release = try await latest()
            if newest.version < release.version {
                guard canReplace else {
                    onNote("Move Oops to Applications to update")
                    return
                }
                onNote("Updating to \(release.version)…")
                let app = try await download(release, to: folder)
                try await verify(app, version: release.version)
                guard Release.build(of: app)?.isNewer(than: newest) == true else { throw OopsError("The download is not newer than this copy.") }
                try await whenUnused(while: isEnabled, check: { try await verify(app, version: release.version) }, install: {
                    guard try install(app, version: release.version) else { return }
                    // Quitting skips the usual cleanup.
                    Unpack.remove(folder)
                    NSApp.terminate(nil)
                })
                onNote(nil)
                return
            }
            onNote("Up to date · \(current)")
        } catch {
            // Tried again at the next check; nothing the user must do.
            NSLog("Oops update failed: %@", error.localizedDescription)
            onNote("Could not update")
        }
        // The result stays for a moment; a new check does not have to wait for it.
        clearing = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { self?.onNote(nil) }
        }
    }

    /// Installs once nobody uses the window, or not at all if auto-update (or Claude access, for Claude's request) is turned off meanwhile.
    func whenUnused(while isEnabled: (@MainActor () -> Bool)? = nil, check: () async throws -> Void, install: () throws -> Void) async throws {
        let isEnabled = isEnabled ?? self.isEnabled
        while isEnabled() {
            if mayRestart() {
                // Once more, because the wait may have been long.
                try await check()
                // That took a moment too, and someone may have opened the window or turned auto-update off.
                if isEnabled(), mayRestart() { return try install() }
            }
            try await Task.sleep(for: .seconds(1))
        }
    }

    func latest() async throws -> Release {
        var request = URLRequest(url: try Release.latest(of: repository))
        request.httpMethod = "HEAD"
        let (bytes, answer) = try await ask(request, follows: false)
        bytes.task.cancel()
        return try Release(status: answer.statusCode, location: answer.value(forHTTPHeaderField: "Location"), repository: repository)
    }

    nonisolated private func ask(_ request: URLRequest, follows: Bool) async throws -> (URLSession.AsyncBytes, HTTPURLResponse) {
        var request = request
        // Otherwise an answer up to a minute old may come from the cache.
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.httpShouldHandleCookies = false
        // A compressed answer would not have the size that Content-Length says.
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        let (bytes, answer) = try await session.bytes(for: request, delegate: Redirects(follows: follows))
        guard let answer = answer as? HTTPURLResponse else { throw OopsError("GitHub did not answer.") }
        return (bytes, answer)
    }

    /// GitHub keeps downloads on another server. Oops goes there only over https.
    private final class Redirects: NSObject, URLSessionTaskDelegate {
        private let follows: Bool
        init(follows: Bool) { self.follows = follows }

        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest) async -> URLRequest? {
            follows && request.url?.scheme == "https" ? request : nil
        }
    }

    /// Off the main thread, like `verify`: both take a while.
    nonisolated func download(_ release: Release, to folder: URL) async throws -> URL {
        let (bytes, answer) = try await ask(URLRequest(url: release.zip), follows: true)
        // Leaving early, for any reason, also ends the download.
        defer { bytes.task.cancel() }
        guard answer.statusCode == 200 else { throw OopsError("GitHub did not answer.") }
        let size = try Release.size(answer.value(forHTTPHeaderField: "Content-Length"))
        let zip = try await Data(bytes, limit: size)
        guard zip.count == size else { throw OopsError("The download failed.") }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "Oops.zip")
        try zip.write(to: file)
        let unpacked = folder.appending(path: "unpacked")
        try await Unpack.zip(file, to: unpacked, maxSize: Release.maxSize)
        return try Release.onlyApp(in: unpacked)
    }

    /// Same identifier, same team, Developer ID, notarized, every nested part intact, and the version
    /// the release promised.
    nonisolated func verify(_ app: URL, version: Version) async throws {
        var code: SecStaticCode?
        var requirement: SecRequirement?
        let text = Signature.requirement(identifier: bundleID, team: team)
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code,
              SecRequirementCreateWithString(text as CFString, [], &requirement) == errSecSuccess, let requirement else {
            throw OopsError("Could not check the download.")
        }
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate)
        guard SecStaticCodeCheckValidity(code, flags, requirement) == errSecSuccess else {
            throw OopsError("The download is not signed by Oops's developer.")
        }
        guard Release.build(of: app) != nil else { throw OopsError("The download has no build number.") }
        guard Release.version(of: app) == version else { throw OopsError("The download is not the expected version.") }
    }

    /// Swaps the app in place and has the new copy opened quietly, once this one is gone.
    /// Returns false, and changes nothing, if the installed copy is not older any more, in version and build number.
    func install(_ app: URL, version: Version) throws -> Bool {
        guard let build = Release.build(of: app), build.version == version else { throw OopsError("The download is not the expected version.") }
        guard build.isNewer(than: newest) else { return false }
        try replace(with: app) {
            // Much may have changed while the lock was waited for, such as Claude's program installing it.
            guard build.isNewer(than: newest) else { throw OopsError("The installed copy is not older any more.") }
        }
        let reopen = Process()
        reopen.executableURL = URL(filePath: "/bin/sh")
        reopen.arguments = ["-c", Reopen.script(), installed.path, String(ProcessInfo.processInfo.processIdentifier), Self.quietly]
        try reopen.run()
        return true
    }

    /// Swaps the app in one step, under the update lock. `check` runs under the lock right before, and stops it by throwing.
    func replace(with app: URL, check: () throws -> Void = {}) throws {
        _ = try? FileManager.default.createDirectory(at: Self.lock.deletingLastPathComponent(), withIntermediateDirectories: true,
                                                    attributes: [.posixPermissions: 0o700])
        guard let held = FileLock(Self.lock, waiting: .seconds(30)) else { throw OopsError("Another update is being installed.") }
        defer { withExtendedLifetime(held) {} }
        try check()
        _ = try FileManager.default.replaceItemAt(installed, withItemAt: app)
    }

    /// The app at `app` is signed by Oops's developer.
    nonisolated func isSigned(_ app: URL) -> Bool {
        var code: SecStaticCode?
        var requirement: SecRequirement?
        let text = Signature.requirement(identifier: bundleID, team: team)
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code,
              SecRequirementCreateWithString(text as CFString, [], &requirement) == errSecSuccess, let requirement else { return false }
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate)
        return SecStaticCodeCheckValidity(code, flags, requirement) == errSecSuccess
    }
}
