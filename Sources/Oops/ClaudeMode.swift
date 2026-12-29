import AppKit
import OopsCore
import ServiceManagement

/// Oops as Claude starts it, with `--mcp`: no icon, no window, no model of the app, and the keyboard is never switched.
/// It changes the saved rules by itself, under their lock, and tells the open app to read them again. For an update it asks
/// the open app, or installs by itself when Oops is closed.
@MainActor
enum ClaudeMode {
    /// Without content: a program that sends it can only make Oops read its own rules again.
    static let rulesChanged = Notification.Name("co.superdone.oops.rulesChanged")
    /// Without content: a program that sends it can only make Oops install a signed release, which it does anyway.
    static let updateNow = Notification.Name("co.superdone.oops.updateNow")

    private static let bundleID = Bundle.main.bundleIdentifier ?? ""
    private static let installed = Bundle.main.bundleURL
    private static let ownBuild = Build.current
    private static var isAllowed: Bool { ClaudeAccess.isOn(bundleID: bundleID) }
    private static let defaults = UserDefaults.standard

    static func app() -> MCPApp {
        let tools = OopsTools.tools(status: { limit, offset, _ in await status(limit: limit, offset: offset) },
                                    set: { app, language, _ in await set(app, to: language) },
                                    remove: { app, _ in await remove(app) },
                                    check: { await updates.check($0) },
                                    update: { await updates.update($0) })
        return OopsTools.app(version: ownBuild?.description ?? "", tools: tools, isAllowed: { isAllowed }, replacedBy: replacedBy)
    }

    /// The version on the disk, if an update has put another build there since this program started.
    private static func replacedBy() -> String? {
        guard let build = Release.build(of: installed), build != ownBuild else { return nil }
        return build.description
    }

    /// The app that a person opened. This program never counts: it has no `NSApplication`, so macOS does not list it.
    private static var isAppOpen: Bool {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).contains { $0.processIdentifier != getpid() }
    }

    private static func synchronize() { CFPreferencesAppSynchronize(bundleID as CFString) }

    private static func refusal(_ error: Error) -> MCPResult {
        .message((error as? OopsTools.Refusal)?.message ?? "\(error.localizedDescription) Nothing was changed.", isError: true)
    }

    // MARK: - The rules

    private static func status(limit: Int, offset: Int) async -> MCPResult {
        synchronize()
        let layouts = Keyboard.choices()
        guard let rules = Rule.peek(from: defaults) else {
            return .message("The saved list of apps could not be read. The person can open Oops, which puts it aside and starts a new one.", isError: true)
        }
        return OopsTools.status(rules: rules, layouts: layouts, version: Release.build(of: installed)?.description ?? "",
                                isOpen: isAppOpen, autoUpdate: defaults.object(forKey: "autoUpdate") as? Bool ?? true,
                                autoLaunch: SMAppService.mainApp.status == .enabled, limit: limit, offset: offset)
    }

    /// The apps a language can be kept for, as the window offers them.
    private static func apps() async throws -> [OopsTools.App] {
        let hidden = Keyboard.panelOnlyApps.union([bundleID])
        let found = try await limited(OopsTools.timeLimit) { await Task.detached { AppList.installed() }.value }
        return found.filter { !hidden.contains($0.id) }.map { OopsTools.App(id: $0.id, name: $0.name) }
    }

    private static func set(_ asked: String, to language: String) async -> MCPResult {
        do {
            let apps = try await apps()
            let layouts = Keyboard.choices()
            // Access is read once more right before the change: the person may have turned it off meanwhile.
            guard isAllowed else { return .message(OopsTools.whereToAllow, isError: true) }
            var chosen: OopsTools.App?
            let rules = try RuleStore.change(defaults, synchronize: synchronize) { rules in
                let app = try OopsTools.choose(asked, apps: apps, rules: rules)
                chosen = app
                return try OopsTools.setting(app, to: language, in: rules, layouts: layouts)
            }
            told()
            guard let chosen else { return .message("Oops could not save the change. Nothing was changed.", isError: true) }
            return OopsTools.setAnswer(chosen, language: language, rules: rules, layouts: layouts)
        } catch {
            return refusal(error)
        }
    }

    private static func remove(_ asked: String) async -> MCPResult {
        guard isAllowed else { return .message(OopsTools.whereToAllow, isError: true) }
        do {
            var chosen: OopsTools.App?
            let rules = try RuleStore.change(defaults, synchronize: synchronize) { rules in
                let app = try OopsTools.chooseRuled(asked, rules: rules)
                chosen = app
                return rules.filter { $0.app != app.id }
            }
            told()
            guard let chosen else { return .message("Oops could not save the change. Nothing was changed.", isError: true) }
            return OopsTools.removeAnswer(chosen, rules: rules)
        } catch {
            return refusal(error)
        }
    }

    /// The open app reads the rules again.
    private static func told() {
        DistributedNotificationCenter.default().postNotificationName(rulesChanged, object: nil, userInfo: nil, deliverImmediately: true)
    }

    // MARK: - Update

    private static let updater: Updater = {
        func info(_ key: String) -> String { Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "" }
        return Updater(repository: info("OopsUpdateRepository"), team: info("OopsTeam"))
    }()

    private static let updates = makeUpdates()

    private static func makeUpdates() -> ClaudeUpdate {
        ClaudeUpdate(ClaudeUpdate.World(
            isSet: updater.isSet,
            installed: { Release.build(of: installed) },
            latest: { try await updater.latest() },
            canReplace: { updater.canReplace },
            isAppOpen: { isAppOpen },
            isAllowed: { isAllowed },
            askApp: { DistributedNotificationCenter.default().postNotificationName(updateNow, object: nil, userInfo: nil, deliverImmediately: true) },
            fetch: { try await updater.download($0, to: folder) },
            verify: { app, release in
                try await updater.verify(app, version: release.version)
                guard let build = Release.build(of: app), let now = Release.build(of: installed), build.isNewer(than: now) else {
                    throw OopsError("The download is not newer than the installed copy.")
                }
            },
            replace: { app, check in try updater.replace(with: app, check: check) },
            isInstalledSigned: { updater.isSigned(installed) },
            cleanUp: { Unpack.remove(folder) }))
    }

    /// One per program; removed after every update.
    private static let folder = FileManager.default.temporaryDirectory.appending(path: "Oops-update-" + UUID().uuidString)
}
