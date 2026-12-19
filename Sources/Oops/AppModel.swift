import AppKit
@preconcurrency import Carbon
import OopsCore
import ServiceManagement
import UniformTypeIdentifiers

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var rules: [Rule]
    @Published private(set) var layouts: [Layout] = []
    /// The app in front. Oops itself does not count.
    @Published private(set) var front: AppInfo?
    @Published private(set) var current: String?
    @Published var message: String?
    /// The apps to choose from, while the list is open.
    @Published private(set) var choices: [AppInfo]?
    @Published private(set) var updateNote: String?
    /// Oops opens at login. Always what macOS says, because it can also be changed in System Settings.
    @Published private(set) var autoLaunch = false
    /// Install new versions by itself. Turning it on checks at once.
    @Published var autoUpdate: Bool {
        didSet {
            defaults.set(autoUpdate, forKey: "autoUpdate")
            if autoUpdate, !oldValue { Task { await updater.check() } }
        }
    }

    /// The bundle identifier up to 0.2.2.
    static let oldBundleID = "com.arkonelizarov.oops"
    private let move: Move.Result
    private let isReadOnly = Place.isReadOnly(Bundle.main.bundleURL)
    /// Opens the window of Oops.
    var showWindow: () -> Void = {}
    private static let damagedRules = "Your list of apps could not be read. Please add them again."

    private let defaults: UserDefaults
    private let updater: Updater
    private var keeper: Keeper
    private var follow: Task<Void, Never>?

    /// Does nothing to the Mac until `start`.
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        move = UserDefaults(suiteName: Self.oldBundleID).map { Move.settings(from: $0, to: defaults) } ?? .nothing
        if move == .failed { NSLog("Oops could not move its settings and will try again at the next start") }
        let saved = Rule.load(from: defaults)
        rules = saved
        keeper = Keeper(rules: Rule.table(saved), free: defaults.string(forKey: "free"))
        autoUpdate = defaults.object(forKey: "autoUpdate") as? Bool ?? true
        func info(_ key: String) -> String { Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "" }
        updater = Updater(repository: info("OopsUpdateRepository"), team: info("OopsTeam"))
    }

    /// `mayRestart` says whether an update would disturb nobody.
    func start(mayRestart: @escaping @MainActor () -> Bool) {
        if AutoLaunch.turnsOnAtStart(defaults, after: move, isReadOnly: isReadOnly) {
            setAutoLaunch(true)
        } else {
            readAutoLaunch()
        }
        if defaults.bool(forKey: Move.unknownLogin) { message = "Turn on Auto-launch to keep your layouts after a restart." }
        if defaults.bool(forKey: Rule.damaged) { message = Self.damagedRules }
        updater.onNote = { [weak self] in self?.updateNote = $0 }
        updater.start(isEnabled: { [weak self] in self?.autoUpdate ?? false },
                      mayRestart: mayRestart)

        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(appActivated), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        workspace.addObserver(self, selector: #selector(layoutChanged), name: NSWorkspace.didWakeNotification, object: nil)
        // Without `deliverImmediately`, macOS holds these back while Oops is in the background, which is always.
        let system = DistributedNotificationCenter.default()
        system.addObserver(self, selector: #selector(layoutChanged), name: .init(kTISNotifySelectedKeyboardInputSourceChanged as String),
                           object: nil, suspensionBehavior: .deliverImmediately)
        system.addObserver(self, selector: #selector(layoutsChanged), name: .init(kTISNotifyEnabledKeyboardInputSourcesChanged as String),
                           object: nil, suspensionBehavior: .deliverImmediately)
        layouts = Keyboard.choices()
        activate(NSWorkspace.shared.frontmostApplication)
    }

    func windowOpens() {
        // It may have been changed in System Settings meanwhile.
        readAutoLaunch()
        message = Place.message(message, app: "Oops", isReadOnly: isReadOnly)
    }

    // MARK: - What happens on the Mac

    @objc private func appActivated(_ note: Notification) {
        activate(note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)
    }

    @objc private func layoutChanged() { obey(keeper.layoutChanged(situation())) }

    @objc private func layoutsChanged() {
        layouts = Keyboard.choices()
        obey(keeper.rulesChanged(Rule.table(rules), situation()))
    }

    private func activate(_ app: NSRunningApplication?) {
        // Oops's own window, the lock screen and password prompts are not a move to another app.
        let ignored = [Bundle.main.bundleIdentifier, "com.apple.loginwindow", "com.apple.SecurityAgent"]
        if let id = app?.bundleIdentifier, ignored.contains(id) { return }
        front = app.flatMap { app in app.bundleIdentifier.map { AppInfo(id: $0, name: app.localizedName ?? $0) } }
        obey(keeper.activated(app?.bundleIdentifier, situation()))
        keepChecking(atLeast: Keeper.settling)
    }

    private func obey(_ action: Keeper.Action) {
        switch action {
        case .select(let id): Keyboard.select(id)
        case .wait: if follow == nil { keepChecking(atLeast: 0) }
        case .nothing: break
        }
        let now = situation().current
        if current != now { current = now }
        if let free = keeper.free, free != defaults.string(forKey: "free") { defaults.set(free, forKey: "free") }
    }

    /// Looks again for a moment after a change of app, because a late switch may still arrive, and for as long
    /// as the keeper waits for a password field or a panel to close.
    private func keepChecking(atLeast time: Double) {
        follow?.cancel()
        follow = Task { [weak self] in
            var passed = 0.0
            while true {
                // A panel or a password field may stay for long.
                let pause = passed < Keeper.settling ? 0.1 : passed < 10 ? 0.25 : 1
                try? await Task.sleep(for: .seconds(pause))
                guard !Task.isCancelled, let self else { return }
                passed += pause
                let action = self.keeper.check(situation())
                if action == .nothing, passed >= time { break }
                self.obey(action)
            }
            self?.follow = nil
        }
    }

    // MARK: - Rules

    var currentLayout: Layout? { layouts.first { $0.id == current } }

    /// The rule that holds the layout right now.
    var activeRule: Rule? { rules.first { $0.app == front?.id && layouts.map(\.id).contains($0.layout) } }

    /// Shows every app without a rule: the recommended ones, the one in front, the open ones, then the rest.
    func openList() {
        clearMessage()
        choices = []
        Task {
            let installed = await Task.detached { AppList.installed() }.value
            guard choices != nil else { return }
            let running = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
            let open = Set(running.compactMap(\.bundleIdentifier))
            let known = Set(installed.map(\.id))
            let elsewhere = running.compactMap { $0.bundleURL }.compactMap { AppList.app(at: $0.path) }.filter { !known.contains($0.id) }
            let hidden = Keyboard.panelOnlyApps.union(rules.map(\.app)).union([Bundle.main.bundleIdentifier ?? ""])
            let all = (elsewhere + installed).filter { !hidden.contains($0.id) }
            let (recommended, others) = Recommended.split(all) { $0.id }
            choices = recommended
                + others.filter { $0.id == front?.id }
                + others.filter { $0.id != front?.id && open.contains($0.id) }
                + others.filter { $0.id != front?.id && !open.contains($0.id) }
        }
    }

    func closeList() {
        guard choices != nil else { return }
        choices = nil
        obey(keeper.check(situation()))
    }

    /// While the user types in the search, Oops counts as a panel on top, so any layout is fine there.
    private func situation() -> Keeper.Situation {
        var situation = Keyboard.situation()
        if choices != nil { situation.isPanelOpen = true }
        return situation
    }

    /// Starts with English for a recommended app, otherwise with the layout that is on now, if it is one Oops offers.
    func add(_ app: AppInfo) {
        closeList()
        guard let layout = Recommended.layout(for: app.id, current: currentLayout, from: layouts) else { return }
        guard !rules.contains(where: { $0.app == app.id }) else { return }
        save(rules + [Rule(app: app.id, name: app.name, layout: layout.id)])
    }

    /// For apps outside the usual folders.
    func chooseApp() {
        closeList()
        // The panel takes the keyboard, which closes the window of Oops. Without it nobody would see what came of the choice.
        defer { showWindow() }
        let panel = NSOpenPanel()
        panel.title = "Choose an App"
        panel.prompt = "Add"
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(filePath: "/Applications")
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let app = AppList.app(at: url.path) else {
            message = "A language cannot be locked to this app"
            return
        }
        if Keyboard.panelOnlyApps.contains(app.id) {
            message = "A language cannot be locked to \(app.name)"
            return
        }
        add(app)
    }

    func set(_ layout: String, for rule: Rule) {
        save(rules.map { $0.id == rule.id ? Rule(app: $0.app, name: $0.name, layout: layout) : $0 })
    }

    func remove(_ rule: Rule) { save(rules.filter { $0.id != rule.id }) }

    private func save(_ new: [Rule]) {
        rules = new
        // Encoding a few strings cannot fail.
        defaults.set(try? JSONEncoder().encode(new), forKey: "rules")
        obey(keeper.rulesChanged(Rule.table(new), situation()))
    }

    // MARK: - Auto-launch

    func setAutoLaunch(_ on: Bool) {
        defaults.set(on, forKey: "autoLaunch")
        defaults.removeObject(forKey: Move.unknownLogin)
        message = AutoLaunch.set(on, MainApp(), app: "Oops")
        readAutoLaunch()
    }

    func readAutoLaunch() {
        let isOn = MainApp().state == .on
        if autoLaunch != isOn { autoLaunch = isOn }
    }

    /// The window closed or shows the list, so the user has seen the message.
    func clearMessage() {
        if message != nil { defaults.removeObject(forKey: message == Self.damagedRules ? Rule.damaged : Move.unknownLogin) }
        message = nil
    }

    private struct MainApp: LoginItem {
        var state: LoginItemState {
            switch SMAppService.mainApp.status {
            case .enabled: .on
            case .requiresApproval: .needsApproval
            default: .off
            }
        }

        func turnOn() throws { try logged { try SMAppService.mainApp.register() } }
        func turnOff() throws { try logged { try SMAppService.mainApp.unregister() } }

        private func logged(_ change: () throws -> Void) throws {
            do { try change() } catch {
                NSLog("Oops could not change the login item: %@", error.localizedDescription)
                throw error
            }
        }
    }
}
