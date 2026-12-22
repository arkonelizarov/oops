import XCTest
@testable import OopsCore

/// Damages data in a way that can be repeated: the note in a failure names the first number.
struct Random: RandomNumberGenerator {
    private let start: UInt64
    private var state: UInt64
    var note: String { "Random(start: \(start))" }

    init(start: UInt64) { (self.start, state) = (start, start) }
    static func fresh() -> Random { Random(start: .random(in: 0 ... .max)) }

    /// SplitMix64.
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func damage(_ data: Data) -> Data {
        var bytes = [UInt8](data)
        for _ in 0..<Int.random(in: 1...4, using: &self) where !bytes.isEmpty {
            let place = Int.random(in: 0..<bytes.count, using: &self)
            switch Int.random(in: 0..<4, using: &self) {
            case 0: bytes[place] = .random(in: 0 ... .max, using: &self)
            case 1: bytes[place] = UInt8.random(in: 0x30...0x39, using: &self)   // a digit, so that more stays readable
            case 2: bytes.remove(at: place)
            default: bytes.insert(bytes[place], at: place)
            }
        }
        return Data(bytes)
    }
}

/// Waits for a helper to end, but not for ever, and returns its status. Not `waitUntilExit`: after an `await` it sometimes never returned.
func status(of process: Process, within limit: TimeInterval = 60) -> Int32? {
    let end = Date(timeIntervalSinceNow: limit)
    while process.isRunning, Date() < end { usleep(5_000) }
    if process.isRunning { kill(process.processIdentifier, SIGKILL); return nil }
    return process.terminationStatus
}

/// GitHub, without the network. Answers by the last part of the address.
private final class FakeGitHub: URLProtocol {
    enum Answer {
        /// With nil for the length, the answer does not say how long it is.
        case data(Data, length: Int?), cutOff(Data, length: Int), moved(String), status(Int), offline
    }
    // Safe: a test writes these only while no request runs, and an updater asks one thing at a time.
    nonisolated(unsafe) static var answers: [String: Answer] = [:]
    nonisolated(unsafe) static var requests: [URLRequest] = []

    static var network: URLSessionConfiguration {
        let configuration = Updater.network
        configuration.protocolClasses = [FakeGitHub.self]
        return configuration
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        let url = request.url!
        Self.requests.append(request)
        func answer(_ status: Int, _ fields: [String: String] = [:]) -> HTTPURLResponse {
            HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: fields)!
        }
        func send(_ answer: HTTPURLResponse, _ data: Data = Data()) {
            client?.urlProtocol(self, didReceive: answer, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
        }
        switch Self.answers[url.lastPathComponent] ?? .offline {
        case .data(let data, let length):
            send(answer(200, length.map { ["Content-Length": "\($0)"] } ?? [:]), data)
            client?.urlProtocolDidFinishLoading(self)
        case .cutOff(let data, let length):
            send(answer(200, ["Content-Length": "\(length)"]), data)
            client?.urlProtocol(self, didFailWithError: URLError(.networkConnectionLost))
        case .moved(let location):
            var next = request
            next.url = URL(string: location)
            let moved = answer(302, ["Location": location])
            client?.urlProtocol(self, wasRedirectedTo: next, redirectResponse: moved)
            // Whoever does not follow gets this answer itself. Without its end, they would wait for ever.
            send(moved)
            client?.urlProtocolDidFinishLoading(self)
        case .status(let status):
            send(answer(status))
            client?.urlProtocolDidFinishLoading(self)
        case .offline:
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
        }
    }
}

/// Whatever goes wrong with an update, the installed copy stays. The apps here are made up and have another identifier.
@MainActor
final class UpdateTests: XCTestCase {
    private var folder = URL(filePath: "/")
    private var installed: URL { folder.appending(path: "Applications/Oops.app") }

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "OopsTests-" + UUID().uuidString)
        try makeApp(installed, version: "0.1.0", number: 1)
    }
    override func tearDown() async throws {
        FakeGitHub.answers = [:]
        // macOS may have noticed the made-up apps, and must not keep them in mind. If it has not, this fails, and that is fine.
        for app in [installed, folder.appending(path: "new/Oops.app")] {
            let forget = Process()
            forget.executableURL = URL(filePath: "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister")
            forget.arguments = ["-u", app.path]
            forget.standardOutput = FileHandle.nullDevice
            forget.standardError = FileHandle.nullDevice
            try forget.run()
            _ = status(of: forget)
        }
        try FileManager.default.removeItem(at: folder)
    }

    private func makeApp(_ app: URL, version: String, number: Int = 2) throws {
        let contents = app.appending(path: "Contents")
        try FileManager.default.createDirectory(at: contents.appending(path: "MacOS"), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: URL(filePath: "/usr/bin/true"), to: contents.appending(path: "MacOS/Example"))
        let info = ["CFBundleIdentifier": "com.example.oops", "CFBundleShortVersionString": version, "CFBundleVersion": String(number), "CFBundleExecutable": "Example", "CFBundlePackageType": "APPL"]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: contents.appending(path: "Info.plist"))
        try run("/usr/bin/codesign", "--force", "--sign", "-", app.path)
    }
    private func run(_ tool: String, _ arguments: String..., in place: URL? = nil) throws {
        let process = Process()
        process.executableURL = URL(filePath: tool)
        process.arguments = arguments
        process.currentDirectoryURL = place
        process.standardError = FileHandle.nullDevice
        try process.run()
        XCTAssertEqual(status(of: process), 0, tool)
    }
    /// An update that is fine in every way, except that Apple and Oops's developer never signed it.
    private func makeZip(version: String, extra: String? = nil) throws -> Data {
        let app = folder.appending(path: "new/Oops.app"), zip = folder.appending(path: "new.zip")
        try makeApp(app, version: version)
        if let extra {
            let file = app.deletingLastPathComponent().appending(path: extra)
            try Data("extra".utf8).write(to: file)
            defer { try? FileManager.default.removeItem(at: file) }
            try? FileManager.default.removeItem(at: zip)
            // Not `ditto`: it would leave out names that begin with "._".
            try run("/usr/bin/zip", "-q", "-r", zip.path, "Oops.app", extra, in: app.deletingLastPathComponent())
            return try Data(contentsOf: zip)
        }
        try run("/usr/bin/ditto", "-c", "-k", "--norsrc", "--keepParent", app.path, zip.path)
        return try Data(contentsOf: zip)
    }
    private func updater() -> Updater {
        let updater = Updater(repository: "example/example", team: "ABCDE12345", bundleID: "com.example.oops", current: Build(version: Version("0.1.0")!, number: 1),
                              installed: installed, network: FakeGitHub.network)
        updater.allow(isEnabled: { true }, mayRestart: { true })
        return updater
    }
    private func release(_ version: String) -> FakeGitHub.Answer { .moved("https://github.com/example/example/releases/tag/v" + version) }
    private func notes() async -> [String] {
        let updater = updater()
        var notes: [String] = []
        updater.onNote = { if let note = $0 { notes.append(note) } }
        await updater.check()
        return notes
    }

    func testNothingIsInstalledIfOopsIsUsedOrTurnedOffDuringTheLastCheck() async throws {
        let updater = Updater(repository: "example/example", team: "ABCDE12345")
        var isOn = true, isUnused = true, checks = 0, installs = 0
        updater.allow(isEnabled: { isOn }, mayRestart: { isUnused })

        // The window opens during the check and closes a moment later: checked again, then installed.
        try await updater.whenUnused(check: {
            checks += 1
            if checks == 1 {
                isUnused = false
                Task { try? await Task.sleep(for: .milliseconds(200)); isUnused = true }
            }
        }, install: {
            XCTAssertTrue(isUnused)
            installs += 1
        })
        XCTAssertEqual([checks, installs], [2, 1])

        try await updater.whenUnused(check: { isOn = false }, install: { installs += 1 })
        XCTAssertEqual(installs, 1, "turned off during the check")
    }

    func testAnUpdateSignedBySomeoneElseIsRejected() async {
        let updater = Updater(repository: "example/example", team: "ABCDE12345")
        for path in ["/System/Applications/Calculator.app", "/nowhere/Oops.app"] {
            do {
                try await updater.verify(URL(filePath: path), version: Version("1")!)
                XCTFail("\(path) was accepted")
            } catch {}
        }
    }

    func testOnlyANewerReleaseIsLoaded() async throws {
        for version in ["0.1.0", "0.0.9"] {
            FakeGitHub.answers = ["latest": release(version)]
            let notes = await notes()
            XCTAssertEqual(notes, ["Checking…", "Up to date · 0.1.0 (1)"])
        }
    }

    /// Someone put a newer copy in place by hand, while this one kept running.
    func testACopyReplacedByHandIsNotReplacedByAnOlderOne() async throws {
        let app = folder.appending(path: "new/Oops.app")
        try makeApp(app, version: "0.2.0")
        for version in ["0.2.0", "0.3.0"] {
            try FileManager.default.removeItem(at: installed)
            try makeApp(installed, version: version)
            FakeGitHub.answers = ["latest": release("0.2.0")]
            let notes = await notes()
            XCTAssertEqual(notes, ["Checking…", "Up to date · 0.1.0 (1)"])
            XCTAssertFalse(try updater().install(app, version: Version("0.2.0")!))
            XCTAssertEqual(Release.version(of: installed), Version(version))
        }
    }

    /// A build that is newer in version but not in build number, or the other way round, could be an old one passed off as new.
    func testAnUpdateMustBeNewerInVersionAndBuildNumber() throws {
        let app = folder.appending(path: "new/Oops.app")
        for (version, number) in [("0.2.0", 1), ("0.1.0", 5), ("0.0.9", 9)] {
            try? FileManager.default.removeItem(at: app)
            try makeApp(app, version: version, number: number)
            XCTAssertFalse(try updater().install(app, version: Version(version)!), "\(version) (\(number))")
            XCTAssertEqual(Release.build(of: installed), Build(version: Version("0.1.0")!, number: 1))
        }
        // Another version than the release promised.
        try? FileManager.default.removeItem(at: app)
        try makeApp(app, version: "0.2.0", number: 2)
        XCTAssertThrowsError(try updater().install(app, version: Version("0.3.0")!))
        XCTAssertEqual(Release.build(of: installed), Build(version: Version("0.1.0")!, number: 1))
    }

    /// A file beside the app would otherwise be removed without a word, and the signature says nothing about it.
    func testAnArchiveWithSomethingExtraIsRefused() async throws {
        let updater = updater(), release = try Release(status: 302, location: "https://github.com/example/example/releases/tag/v0.2.0", repository: "example/example")
        for extra in [nil, "Read me.txt", "._hidden"] {
            try? FileManager.default.removeItem(at: folder.appending(path: "new"))
            let zip = try makeZip(version: "0.2.0", extra: extra), name = extra ?? "nothing extra"
            FakeGitHub.answers = ["Oops.zip": .data(zip, length: zip.count)]
            do {
                _ = try await updater.download(release, to: folder.appending(path: "download " + name))
                XCTAssertNil(extra)
            } catch { XCTAssertNotNil(extra, "\(error)") }
        }
    }

    func testABadUpdateLeavesTheInstalledCopy() async throws {
        let zip = try makeZip(version: "0.2.0")
        let newer = release("0.2.0"), updating = ["Updating to 0.2.0…"], server = "https://example.com/file"
        let cases: [(String, [String: FakeGitHub.Answer], [String])] = [
            ("offline", [:], []),
            ("no release", ["latest": .status(404)], []),
            ("too many questions", ["latest": .status(403)], []),
            ("a page instead of a release", ["latest": .data(Data("<html>".utf8), length: 6)], []),
            ("another owner", ["latest": .moved("https://github.com/else/example/releases/tag/v0.2.0")], []),
            ("offline during the download", ["latest": newer], updating),
            ("no archive", ["latest": newer, "Oops.zip": .status(404)], updating),
            ("cut off", ["latest": newer, "Oops.zip": .cutOff(zip.prefix(200), length: zip.count)], updating),
            ("no size", ["latest": newer, "Oops.zip": .data(zip, length: nil)], updating),
            ("too large", ["latest": newer, "Oops.zip": .data(zip, length: Release.maxSize + 1)], updating),
            ("too short", ["latest": newer, "Oops.zip": .data(zip.dropLast(), length: zip.count)], updating),
            ("longer than promised", ["latest": newer, "Oops.zip": .data(zip + [0], length: zip.count)], updating),
            ("sent on without https", ["latest": newer, "Oops.zip": .moved("http://example.com/file"), "file": .data(zip, length: zip.count)], updating),
            ("not a zip", ["latest": newer, "Oops.zip": .data(Data("no zip".utf8), length: 6)], updating),
            ("not signed by the developer", ["latest": newer, "Oops.zip": .moved(server), "file": .data(zip, length: zip.count)], updating),
        ]
        for (name, answers, between) in cases {
            (FakeGitHub.answers, FakeGitHub.requests) = (answers, [])
            let notes = await notes()
            XCTAssertEqual(notes, ["Checking…"] + between + ["Could not update"], name)
            XCTAssertEqual(Release.version(of: installed), Version("0.1.0"), name)
            XCTAssertTrue(FakeGitHub.requests.allSatisfy { $0.url?.scheme == "https" }, name)
        }
        // The last one went all the way: the page, the archive and the server GitHub sent it on to.
        XCTAssertEqual(FakeGitHub.requests.map { "\($0.httpMethod ?? "") \($0.url?.absoluteString ?? "")" },
                       ["HEAD https://github.com/example/example/releases/latest", "GET https://github.com/example/example/releases/download/v0.2.0/Oops.zip", "GET " + server])
        try run("/usr/bin/codesign", "--verify", "--strict", installed.path)
    }

    func testAnUpdateNeedsAFolderItCanWriteTo() async throws {
        let applications = installed.deletingLastPathComponent().path
        FakeGitHub.answers = ["latest": release("0.2.0")]
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: applications)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: applications) }
        let notes = await notes()
        XCTAssertEqual(notes, ["Checking…", "Move Oops to Applications to update"])
    }

    func testAFailedSwapLeavesTheInstalledCopy() throws {
        XCTAssertThrowsError(try updater().install(folder.appending(path: "nowhere/Oops.app"), version: Version("0.2.0")!))
        let app = folder.appending(path: "new/Oops.app"), applications = installed.deletingLastPathComponent().path
        try makeApp(app, version: "0.2.0")
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: applications)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: applications) }
        XCTAssertThrowsError(try updater().install(app, version: Version("0.2.0")!))
        XCTAssertEqual(Release.version(of: installed), Version("0.1.0"))
        try run("/usr/bin/codesign", "--verify", "--strict", installed.path)
    }
}

final class UnpackTests: XCTestCase {
    private var folder = URL(filePath: "/")
    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "OopsTests-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    override func tearDown() {
        Unpack.remove(folder)
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.path))
    }

    private func makeZip(bytes: Int) throws -> URL {
        let source = folder.appending(path: "Some.app"), zip = folder.appending(path: "Some.zip")
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        try Data(count: bytes).write(to: source.appending(path: "big"))
        let pack = Process()
        pack.executableURL = URL(filePath: "/usr/bin/ditto")
        pack.arguments = ["-c", "-k", "--norsrc", "--noextattr", "--keepParent", source.path, zip.path]
        try pack.run()
        XCTAssertEqual(status(of: pack), 0)
        return zip
    }
    private func run(_ tool: String, _ arguments: String..., in place: URL? = nil) throws {
        let process = Process()
        process.executableURL = URL(filePath: tool)
        process.arguments = arguments
        process.currentDirectoryURL = place
        try process.run()
        XCTAssertEqual(status(of: process), 0, tool)
    }
    private func fails(_ expected: Unpack.Failure, _ work: () async throws -> Void) async {
        do {
            try await work()
            XCTFail("\(expected) was not noticed")
        } catch { XCTAssertEqual(error as? Unpack.Failure, expected) }
    }

    func testUnpacksOnlyWithinItsLimits() async throws {
        let zip = try makeZip(bytes: 3_000_000)
        XCTAssertLessThan(try Data(contentsOf: zip).count, 100_000, "only its contents are large")
        try await Unpack.zip(zip, to: folder.appending(path: "good"), maxSize: 3_000_000)
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appending(path: "good/Some.app/big").path))
        await fails(.tooLarge) { try await Unpack.zip(zip, to: folder.appending(path: "large"), maxSize: 2_999_999) }
        // Nobody ever writes to this pipe, so reading it never ends by itself.
        let pipe = folder.appending(path: "Never.zip")
        XCTAssertEqual(mkfifo(pipe.path, 0o600), 0)
        // Many times, because waiting for the ended process sometimes never came back.
        for _ in 0..<30 {
            await fails(.tooSlow) { try await Unpack.zip(pipe, to: folder.appending(path: "slow"), maxSize: 3_000_000, timeout: .milliseconds(50)) }
        }
    }

    func testNothingIsWrittenOutsideTheFolder() async throws {
        let outside = folder.appending(path: "outside")
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        let archives = [
            // "../outside.txt"
            "UEsDBBQAAAAAAChik12DFtyMAQAAAAEAAAAOAAAALi4vb3V0c2lkZS50eHR4UEsBAhQDFAAAAAAAKGKTXYMW3IwBAAAAAQAAAA4AAAAAAAAAAAAAAIABAAAAAC4uL291dHNpZGUudHh0UEsFBgAAAAABAAEAPAAAAC0AAAAAAA==",
            // A link "out" to "../outside", then a file "out/outside.txt".
            "UEsDBAoAAAAAAChik10GUP3wCgAAAAoAAAADAAAAb3V0Li4vb3V0c2lkZVBLAwQUAAAAAAAoYpNdgxbcjAEAAAABAAAADwAAAG91dC9vdXRzaWRlLnR4dHhQSwECHgMKAAAAAAAoYpNdBlD98AoAAAAKAAAAAwAAAAAAAAAAAAAA7aEAAAAAb3V0UEsBAhQDFAAAAAAAKGKTXYMW3IwBAAAAAQAAAA8AAAAAAAAAAAAAAIABKwAAAG91dC9vdXRzaWRlLnR4dFBLBQYAAAAAAgACAG4AAABZAAAAAAA=",
        ]
        for (number, text) in archives.enumerated() {
            let zip = folder.appending(path: "\(number).zip")
            try XCTUnwrap(Data(base64Encoded: text)).write(to: zip)
            // Refusing the whole archive is fine too.
            try? await Unpack.zip(zip, to: folder.appending(path: "in\(number)"), maxSize: 1000)
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appending(path: "outside.txt").path))
            XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: outside.path), [])
        }
    }

    func testAClosedFolderIsRefusedAndRemoved() async throws {
        // "Some.app/closed" may be written to but not read, with a file in it.
        let text = "UEsDBBQAAAAAAABgk10AAAAAAAAAAAAAAAAJAAAAU29tZS5hcHAvUEsDBBQAAAAAAABgk10AAAAAAAAAAAAAAAAQAAAAU29tZS5hcHAvY2xvc2VkL1BLAwQUAAAACAAAYJNdAlMvlyQAAAAgTgAAEwAAAFNvbWUuYXBwL2Nsb3NlZC9iaWftwTEBAAAAwqD1T20ND6AAAAAAAAAAAAAAAAAAAAAAAAAAeDBQSwECFAMUAAAAAAAAYJNdAAAAAAAAAAAAAAAACQAAAAAAAAAAABAA7UEAAAAAU29tZS5hcHAvUEsBAhQDFAAAAAAAAGCTXQAAAAAAAAAAAAAAABAAAAAAAAAAAAAQAMBAJwAAAFNvbWUuYXBwL2Nsb3NlZC9QSwECFAMUAAAACAAAYJNdAlMvlyQAAAAgTgAAEwAAAAAAAAAAAAAApIFVAAAAU29tZS5hcHAvY2xvc2VkL2JpZ1BLBQYAAAAAAwADALYAAACqAAAAAAA="
        let zip = folder.appending(path: "closed.zip"), unpacked = folder.appending(path: "closed")
        try XCTUnwrap(Data(base64Encoded: text)).write(to: zip)
        await fails(.damaged) { try await Unpack.zip(zip, to: unpacked, maxSize: 1_000_000) }
        XCTAssertTrue(FileManager.default.fileExists(atPath: unpacked.path))
        Unpack.remove(unpacked)
        XCTAssertFalse(FileManager.default.fileExists(atPath: unpacked.path))
    }

    func testCountsHiddenDataAndIgnoresRulesOfTheArchive() async throws {
        let inner = folder.appending(path: "inner"), file = inner.appending(path: "file"), zip = folder.appending(path: "hidden.zip"), out = folder.appending(path: "out")
        defer { try? run("/bin/chmod", "-R", "-N", folder.path) }
        try FileManager.default.createDirectory(at: inner.appending(path: "kept"), withIntermediateDirectories: true)
        try Data("x".utf8).write(to: file)
        try Data("x".utf8).write(to: inner.appending(path: "kept/file"))
        try Data(count: 3_000_000).write(to: file.appending(path: "..namedfork/rsrc"))
        try run("/bin/chmod", "+a", "everyone deny delete,delete_child,writesecurity", inner.appending(path: "kept").path)
        try run("/usr/bin/ditto", "-c", "-k", "--rsrc", "--acl", "--sequesterRsrc", inner.path, zip.path)
        await fails(.tooLarge) { try await Unpack.zip(zip, to: out, maxSize: 1_000_000) }
        Unpack.remove(out)
        XCTAssertFalse(FileManager.default.fileExists(atPath: out.path))
        // Without the limit in the way, the rules must not survive either.
        try await Unpack.zip(zip, to: out, maxSize: 10_000_000)
        XCTAssertTrue(FileManager.default.fileExists(atPath: out.appending(path: "kept/file").path))
        Unpack.remove(out)
        XCTAssertFalse(FileManager.default.fileExists(atPath: out.path))
    }

    /// `FileManager` does not tell about files with such names.
    func testCountsAndRemovesWhatMacOSDoesNotShow() async throws {
        let inner = folder.appending(path: "inner"), out = folder.appending(path: "out")
        try FileManager.default.createDirectory(at: inner.appending(path: "._locked"), withIntermediateDirectories: true)
        try Data(count: 3_000_000).write(to: inner.appending(path: "._large"))
        try Data("x".utf8).write(to: inner.appending(path: "._locked/file"))
        let large = folder.appending(path: "large.zip"), locked = folder.appending(path: "locked.zip")
        try run("/usr/bin/zip", "-q", large.path, "._large", in: inner)
        await fails(.tooLarge) { try await Unpack.zip(large, to: out, maxSize: 1_000_000) }
        try await Unpack.zip(large, to: out, maxSize: 3_000_000)
        try FileManager.default.setAttributes([.posixPermissions: 0o300], ofItemAtPath: inner.appending(path: "._locked").path)
        try run("/usr/bin/zip", "-q", locked.path, "._locked", "._locked/file", in: inner)
        await fails(.damaged) { try await Unpack.zip(locked, to: out, maxSize: 3_000_000) }
        Unpack.remove(out)
        XCTAssertFalse(FileManager.default.fileExists(atPath: out.path))
    }

    func testALinkWithTheNameOfTheAppIsNotTheApp() throws {
        XCTAssertNil(Unpack.app(named: "Oops.app", in: folder))
        try FileManager.default.createSymbolicLink(at: folder.appending(path: "Oops.app"), withDestinationURL: URL(filePath: "/System/Applications/Calculator.app"))
        XCTAssertNil(Unpack.app(named: "Oops.app", in: folder))
        try FileManager.default.createDirectory(at: folder.appending(path: "Other.app"), withIntermediateDirectories: true)
        XCTAssertNotNil(Unpack.app(named: "Other.app", in: folder))
    }

    func testRandomArchivesAreUnpackedOrRefused() async throws {
        let good = try Data(contentsOf: makeZip(bytes: 5000)), zip = folder.appending(path: "random.zip")
        var random = Random.fresh()
        for number in 0..<25 {
            try random.damage(good).write(to: zip)
            do {
                try await Unpack.zip(zip, to: folder.appending(path: "random\(number)"), maxSize: 10_000, timeout: .seconds(10))
            } catch Unpack.Failure.tooSlow {
                XCTFail("hangs: \(random.note)")
            } catch {}
        }
    }
}
