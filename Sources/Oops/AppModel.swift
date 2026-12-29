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

    /// Claude may keep languages for apps and update Oops. Off until the person turns it on. Always what is saved.
    @Published private(set) var claudeAccess = false
    /// The window says that Claude has to be connected, from turning access on until the help is opened.
    @Published private(set) var offersClaudeHelp = false
    private var lastAsked: ContinuousClock.Instant?

    /// The bundle identifier up to 0.2.2.
    static let oldBundleID = "com.arkonelizarov.oops"
    private let move: Move.Result
    private let isReadOnly = Place.isReadOnly(Bundle.main.bundleURL)
    /// Opens the window of Oops.
    var showWindow: () -> Void = {}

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
        if let notice = Notice.waiting(in: defaults) { message = notice }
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

        // From the programs that Claude starts. They say nothing but "now", so a forged one can only make Oops read its own
        // rules again, or install a signed release, and the second only while access is on.
        system.addObserver(self, selector: #selector(rulesChangedElsewhere), name: ClaudeMode.rulesChanged, object: nil, suspensionBehavior: .deliverImmediately)
        system.addObserver(self, selector: #selector(updateAsked), name: ClaudeMode.updateNow, object: nil, suspensionBehavior: .deliverImmediately)
        readAccess()
    }

    func windowOpens() {
        // It may have been changed in System Settings meanwhile.
        readAutoLaunch()
        readAccess()
        readRules()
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
        change { rules in rules.contains(where: { $0.app == app.id }) ? rules : rules + [Rule(app: app.id, name: app.name, layout: layout.id)] }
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
        change { rules in rules.map { $0.id == rule.id ? Rule(app: $0.app, name: $0.name, layout: layout) : $0 } }
    }

    func remove(_ rule: Rule) { change { rules in rules.filter { $0.id != rule.id } } }

    private var bundleID: String { Bundle.main.bundleIdentifier ?? "" }
    private func synchronize() { CFPreferencesAppSynchronize(bundleID as CFString) }

    /// On the rules as they are saved now: Claude may have changed them since this window read them.
    private func change(_ transform: ([Rule]) throws -> [Rule]) {
        do {
            show(try RuleStore.change(defaults, synchronize: synchronize, transform))
        } catch {
            message = "Could not save the list of apps. Please try again."
            readRules()
        }
    }

    private func show(_ new: [Rule]) {
        guard new != rules else { return }
        rules = new
        obey(keeper.rulesChanged(Rule.table(new), situation()))
    }

    private func readRules() {
        synchronize()
        show(Rule.load(from: defaults))
    }

    @objc private func rulesChangedElsewhere() { readRules() }

    // MARK: - Claude

    /// What is saved, read again: also changed by `defaults write`, and the window shows only what is true.
    @discardableResult
    private func readAccess() -> Bool {
        let isOn = ClaudeAccess.isOn(bundleID: bundleID)
        if claudeAccess != isOn { claudeAccess = isOn }
        let offers = ConnectHint(defaults).isShown(accessOn: isOn)
        if offersClaudeHelp != offers { offersClaudeHelp = offers }
        return isOn
    }

    func setClaudeAccess(_ on: Bool) {
        defaults.set(on, forKey: ClaudeAccess.key)
        ConnectHint(defaults).accessChanged()
        if readAccess() != on { message = "Could not change Claude access. It stays \(on ? "off" : "on")." }
    }

    func openClaudeHelp() {
        ConnectHint(defaults).helpShown()
        readAccess()
        NSWorkspace.shared.open(ConnectHint.help)
    }

    /// Claude asked for an update: installed by the usual rules, also with Auto-update off, while access stays on.
    /// At most once a minute, so that a flood of requests does not send Oops to GitHub each time.
    @objc private func updateAsked() {
        let clock = ContinuousClock()
        if let last = lastAsked, clock.now - last < ClaudeUpdate.checkPause { return }
        guard readAccess() else { return }
        lastAsked = clock.now
        let updater = updater, stillOn: @MainActor () -> Bool = { [weak self] in self?.readAccess() ?? false }
        Task { await updater.check(asked: stillOn) }
    }

    // MARK: - Auto-launch

    func setAutoLaunch(_ on: Bool) {
        AutoLaunch.remember(on, in: defaults, isReadOnly: isReadOnly)
        message = AutoLaunch.set(on, MainApp(), app: "Oops")
        readAutoLaunch()
    }

    func readAutoLaunch() {
        let isOn = MainApp().state == .on
        if autoLaunch != isOn { autoLaunch = isOn }
    }

    /// The window closed or shows the list, so the user has seen the message.
    func clearMessage() {
        Notice.seen(message, in: defaults)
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
