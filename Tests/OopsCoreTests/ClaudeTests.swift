import XCTest
@testable import OopsCore

private final class Store: SettingsStore {
    var values: [String: Any] = [:]
    func object(forKey key: String) -> Any? { values[key] }
    func set(_ value: Any?, forKey key: String) { values[key] = value }
    func removeObject(forKey key: String) { values[key] = nil }
}

private let en = Layout(id: "com.apple.keylayout.ABC", name: "ABC", language: "en")
private let ru = Layout(id: "com.apple.keylayout.Russian", name: "Russian", language: "ru")
private let terminal = OopsTools.App(id: "com.apple.Terminal", name: "Terminal")
private let warp = OopsTools.App(id: "dev.warp.Warp-Stable", name: "Warp")
private let notes = OopsTools.App(id: "com.apple.Notes", name: "Notes")

/// What Claude can ask of Oops, apart from updates, with made-up apps and layouts.
final class ClaudeToolsTests: XCTestCase {
    private func set(_ name: String, _ language: String, apps: [OopsTools.App] = [terminal, warp, notes], rules: [Rule] = [],
                     layouts: [Layout] = [en, ru]) throws -> [Rule] {
        try OopsTools.setting(try OopsTools.choose(name, apps: apps, rules: rules), to: language, in: rules, layouts: layouts)
    }

    func testKeepsAnAppInALanguage() throws {
        let rules = try set("terminal", "en")
        XCTAssertEqual(rules, [Rule(app: terminal.id, name: "Terminal", layout: en.id)])
        // The same again changes nothing; another language replaces the first.
        XCTAssertEqual(try set("Terminal", "en", rules: rules), rules)
        XCTAssertEqual(try set("Terminal", "ru", rules: rules), [Rule(app: terminal.id, name: "Terminal", layout: ru.id)])
        let answer = OopsTools.setAnswer(terminal, language: "en", rules: rules, layouts: [en, ru])
        XCTAssertFalse(answer.isError)
        XCTAssertEqual(answer.content["language"], .string("en"))
        XCTAssertTrue(OopsTools.setAnswer(terminal, language: "ru", rules: rules, layouts: [en, ru]).isError, "said only from what was saved")
    }

    func testRefusesWhatItCannotDoExactly() {
        func refusal(_ work: () throws -> [Rule]) -> String? {
            do { _ = try work(); return nil } catch { return (error as? OopsTools.Refusal)?.message }
        }
        XCTAssertNotNil(refusal { try set("Terminal", "de") })
        XCTAssertNotNil(refusal { try set("Termin", "en") }, "names are not guessed")
        XCTAssertNotNil(refusal { try set("Terminal", "ru", layouts: [en]) }, "no Russian layout is on")
        let twins = [terminal, OopsTools.App(id: "com.example.Terminal", name: "terminal")]
        XCTAssertNotNil(refusal { try set("Terminal", "en", apps: twins) }, "two apps of one name are not chosen between")
        let full = (0..<OopsTools.maxRules).map { Rule(app: "app\($0)", name: "App \($0)", layout: en.id) }
        XCTAssertNotNil(refusal { try set("Notes", "en", rules: full) })
        XCTAssertNoThrow(try set("App 3", "ru", rules: full), "one that has a rule can still be changed")
    }

    /// Names come from the disk: what Claude sees and what is compared has no control or invisible characters.
    func testNamesAreCleaned() throws {
        let odd = OopsTools.App(id: "com.example.odd", name: "Te\u{202E}rm\ninal\u{200B}")
        XCTAssertEqual(OopsTools.shown(odd.name), "Terminal")
        XCTAssertEqual(try set("Terminal", "en", apps: [odd]).first?.app, odd.id)
        let status = OopsTools.status(rules: [Rule(app: odd.id, name: odd.name, layout: en.id)], layouts: [en], version: "1.1.0 (11)",
                                      isOpen: true, autoUpdate: true, autoLaunch: false, limit: 50, offset: 0)
        XCTAssertEqual(status.content["apps"], .array([.object(["app": .string("Terminal"), "language": .string("en")])]))
    }

    func testStopsKeepingALanguage() throws {
        let rules = [Rule(app: terminal.id, name: "Terminal", layout: en.id), Rule(app: notes.id, name: "Notes", layout: ru.id)]
        let app = try OopsTools.chooseRuled("notes", rules: rules)
        let left = rules.filter { $0.app != app.id }
        XCTAssertEqual(left.map(\.app), [terminal.id])
        XCTAssertFalse(OopsTools.removeAnswer(app, rules: left).isError)
        XCTAssertTrue(OopsTools.removeAnswer(app, rules: rules).isError)
        XCTAssertThrowsError(try OopsTools.chooseRuled("Warp", rules: rules), "only an app with a rule")
    }

    /// The front app and the layout on now are never given; a list is given in parts.
    func testStatusGivesOnlyWhatIsNeeded() {
        let rules = (0..<5).map { Rule(app: "app\($0)", name: "App \($0)", layout: $0 == 4 ? "gone" : en.id) }
        let status = OopsTools.status(rules: rules, layouts: [en], version: "1.1.0 (11)", isOpen: false, autoUpdate: true, autoLaunch: true,
                                      limit: 2, offset: 3)
        XCTAssertEqual(Set(status.content.keys), ["version", "is_open", "auto_update", "auto_launch", "apps", "total", "has_more", "note", "message"])
        XCTAssertEqual(status.content["apps"]?.array?.count, 2)
        XCTAssertEqual(status.content["has_more"], .bool(false))
        XCTAssertEqual(status.content["apps"]?.array?.last, .object(["app": .string("App 4"), "language": .string("off")]))
    }

    /// The tools that Claude sees are the ones in `docs/mcp-tools.json`, which a review reads.
    @MainActor
    func testToolsMatchTheirFile() throws {
        let none: @MainActor @Sendable (MCPCall) async -> MCPResult = { _ in .message("", isError: false) }
        let tools = OopsTools.tools(status: { _, _, _ in .message("", isError: false) }, set: { _, _, _ in .message("", isError: false) },
                                    remove: { _, _ in .message("", isError: false) }, check: none, update: none)
        let made = MCPServer(OopsTools.app(version: "", tools: tools, isAllowed: { true }, replacedBy: { nil })).toolsFile() + Data([0x0A])
        let file = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../docs/mcp-tools.json")
        XCTAssertEqual(String(decoding: made, as: UTF8.self), try String(contentsOf: file, encoding: .utf8))
        for tool in tools {
            XCTAssertLessThanOrEqual(tool.description.count, 500)
            XCTAssertNotNil(tool.name.range(of: "^[a-z_]{1,40}$", options: .regularExpression))
        }
        XCTAssertEqual(tools.map(\.name), ["set_app_language", "remove_app_language", "get_status", "check_for_update", "update"])
        XCTAssertEqual(tools.filter(\.hints.destructive).map(\.name), ["remove_app_language"])
    }
}

final class ClaudeAccessTests: XCTestCase {
    func testOnlyARealYesIsOn() {
        XCTAssertTrue(ClaudeAccess.isOn(true as NSNumber))
        for value: Any? in [nil, false as NSNumber, 1 as NSNumber, "true", "YES", Data([1]), [true]] {
            XCTAssertFalse(ClaudeAccess.isOn(value), "\(String(describing: value))")
        }
    }

    func testTheConnectLineShowsUntilTheHelpIsOpenedOrAccessIsTurnedOff() {
        let store = Store(), hint = ConnectHint(store)
        XCTAssertFalse(hint.isShown(accessOn: false))
        XCTAssertTrue(hint.isShown(accessOn: true))
        hint.helpShown()
        XCTAssertFalse(hint.isShown(accessOn: true))
        hint.accessChanged()
        XCTAssertTrue(hint.isShown(accessOn: true), "turned on again, it is back")
        XCTAssertEqual(ConnectHint.help.absoluteString, "https://superdone.co/oops#claude", "installed copies keep it")
    }
}

/// The window and Claude's programs change the rules one after the other, each on what is saved at that moment.
final class RuleStoreTests: XCTestCase {
    private var folder = URL(filePath: "/")
    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "OopsTests-" + UUID().uuidString)
    }
    override func tearDown() { try? FileManager.default.removeItem(at: folder) }

    func testChangesWhatIsSavedNow() throws {
        let store = Store(), lock = folder.appending(path: "Oops/rules.lock")
        let first = Rule(app: terminal.id, name: "Terminal", layout: en.id), second = Rule(app: notes.id, name: "Notes", layout: ru.id)
        var synced = 0
        // Another program saved one rule; this one adds another, from an older picture of none.
        _ = try RuleStore.change(store, lock: lock, synchronize: { synced += 1 }) { $0 + [first] }
        let rules = try RuleStore.change(store, lock: lock, synchronize: { synced += 1 }) { $0 + [second] }
        XCTAssertEqual(rules, [first, second])
        XCTAssertEqual(synced, 4, "read again before and after each change")
        var info = stat()
        XCTAssertEqual(stat(lock.deletingLastPathComponent().path, &info), 0)
        XCTAssertEqual(info.st_mode & 0o777, 0o700)
        // Refused, nothing is written.
        XCTAssertThrowsError(try RuleStore.change(store, lock: lock, synchronize: {}) { _ in throw OopsTools.Refusal("No") })
        XCTAssertEqual(Rule.peek(from: store), [first, second])
    }

    /// Claude access turned off while the lock is waited for: the list stays as it is.
    func testChecksAccessUnderTheLock() throws {
        let store = Store(), lock = folder.appending(path: "Oops/rules.lock")
        let first = Rule(app: terminal.id, name: "Terminal", layout: en.id)
        _ = try RuleStore.change(store, lock: lock, synchronize: {}) { _ in [first] }
        final class Switch: @unchecked Sendable {
            private let guarding = NSLock()
            private var on = true
            var isOn: Bool { guarding.withLock { on } }
            func turnOff() { guarding.withLock { on = false } }
        }
        let access = Switch(), done = expectation(description: "changed")
        var held = FileLock(lock)
        XCTAssertNotNil(held)
        nonisolated(unsafe) var outcome: Result<[Rule], Error>?
        nonisolated(unsafe) let shared = store
        DispatchQueue.global().async {
            outcome = Result { try RuleStore.change(shared, lock: lock, synchronize: {}, isAllowed: { access.isOn }) { $0 + [Rule(app: notes.id, name: "Notes", layout: ru.id)] } }
            done.fulfill()
        }
        // While the change waits for the lock, the person turns access off; then the lock is let go.
        Thread.sleep(forTimeInterval: 0.3)
        access.turnOff()
        held = nil
        wait(for: [done], timeout: 10)
        XCTAssertThrowsError(try outcome?.get()) { XCTAssertEqual(($0 as? OopsTools.Refusal)?.message, OopsTools.whereToAllow) }
        XCTAssertEqual(Rule.peek(from: store), [first])
    }

    func testWaitsForTheLock() throws {
        let lock = folder.appending(path: "rules.lock")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var held = FileLock(lock)
        XCTAssertNotNil(held)
        XCTAssertNil(FileLock(lock, waiting: .milliseconds(100)), "one at a time")
        held = nil
        XCTAssertNotNil(FileLock(lock, waiting: .milliseconds(100)), "let go when it is gone")
    }

    func testPeekingChangesNothing() {
        let store = Store()
        XCTAssertEqual(Rule.peek(from: store), [])
        store.values["rules"] = Data("damaged".utf8)
        XCTAssertNil(Rule.peek(from: store))
        XCTAssertEqual(store.values.count, 1, "damaged rules stay where they are")
    }
}

/// Every way `update` and `check_for_update` can end, with a made-up Mac and GitHub.
@MainActor
final class ClaudeUpdateTests: XCTestCase {
    private var installed: Build? = Build(version: Version("1.1.0")!, number: 11)
    private var latest: Result<Release, Error> = .success(ClaudeUpdateTests.release("1.2.0"))
    private var asked = 0
    private var open = false
    private var allowed = true
    private var signatureFits = true
    private var replaced = 0
    private var cleaned = 0
    private var onReplace: () -> Void = {}
    private var onAsk: () -> Void = {}
    private var fetchError: Error?

    static func release(_ version: String) -> Release {
        try! Release(status: 302, location: "https://github.com/o/r/releases/tag/v\(version)", repository: "o/r")
    }
    private func build(_ version: String) -> Build { Build(version: Version(version)!, number: 12) }

    private func updates(isSet: Bool = true, canReplace: Bool = true) -> ClaudeUpdate {
        ClaudeUpdate(ClaudeUpdate.World(
            isSet: isSet,
            installed: { [unowned self] in installed },
            latest: { [unowned self] in asked += 1; return try latest.get() },
            canReplace: { canReplace },
            isAppOpen: { [unowned self] in open },
            isAllowed: { [unowned self] in allowed },
            askApp: { [unowned self] in onAsk() },
            fetch: { [unowned self] _ in
                if let fetchError { throw fetchError }
                return URL(filePath: "/tmp/new/Oops.app")
            },
            verify: { [unowned self] _, _ in if !signatureFits { throw OopsError("The download is not signed by Oops's developer.") } },
            replace: { [unowned self] _, check in
                onReplace()
                try check()
                replaced += 1
                installed = build(try latest.get().version.description)
            },
            isInstalledSigned: { true },
            cleanUp: { [unowned self] in cleaned += 1 }), appWait: .milliseconds(500))
    }

    private func state(_ result: MCPResult) -> String? { result.content["state"]?.string }
    private let call = MCPCall(stopped: { false })

    func testSaysWhenNothingIsNewer() async {
        latest = .success(Self.release("1.1.0"))
        let updates = updates()
        do { let value = await updates.check(call); XCTAssertEqual(state(value), "up_to_date"); XCTAssertEqual(value.content["installed"], .string("1.1.0 (11)")) }
        do { let value = state(await updates.update(call)); XCTAssertEqual(value, "up_to_date") }
        XCTAssertEqual(replaced, 0)
        XCTAssertEqual(asked, 1, "GitHub is asked at most once a minute")
    }

    func testInstallsWhenOopsIsClosed() async {
        let updates = updates()
        do { let value = state(await updates.check(call)); XCTAssertEqual(value, "available") }
        let result = await updates.update(call)
        XCTAssertEqual(state(result), "installed")
        XCTAssertFalse(result.isError)
        XCTAssertEqual(installed, build("1.2.0"))
        XCTAssertEqual(cleaned, 1)
    }

    func testRefusesAWrongSignature() async {
        signatureFits = false
        let result = await updates().update(call)
        XCTAssertEqual(state(result), "failed")
        XCTAssertTrue(result.isError)
        XCTAssertEqual(replaced, 0)
        XCTAssertEqual(cleaned, 1, "the download is removed")
    }

    func testFailsWithoutGitHubOrADownload() async {
        latest = .failure(OopsError("No network."))
        do { let value = await updates().update(call); XCTAssertEqual(state(value), "failed"); XCTAssertTrue(value.isError) }
        latest = .success(Self.release("1.2.0"))
        fetchError = OopsError("The download broke off.")
        do { let value = state(await updates().update(call)); XCTAssertEqual(value, "failed") }
        do { let value = state(await updates(canReplace: false).update(call)); XCTAssertEqual(value, "failed") }
        do { let value = state(await updates(isSet: false).check(call)); XCTAssertEqual(value, "failed") }
        XCTAssertEqual(replaced, 0)
    }

    /// Open, the app installs it itself. Busy, it waits, and Claude is told so.
    func testAsksTheOpenApp() async {
        open = true
        var asks = 0
        onAsk = { asks += 1 }
        do { let value = state(await updates().update(call)); XCTAssertEqual(value, "waiting") }
        onAsk = { [unowned self] in asks += 1; installed = build("1.2.0") }
        do { let value = state(await updates().update(call)); XCTAssertEqual(value, "installed") }
        XCTAssertEqual(asks, 2)
        XCTAssertEqual(replaced, 0, "this program never replaces an open app")
    }

    /// Under the lock, right before replacing, everything is looked at again.
    func testChecksAgainRightBeforeReplacing() async {
        onReplace = { [unowned self] in allowed = false }
        do { let value = state(await updates().update(call)); XCTAssertEqual(value, "failed") }
        allowed = true
        onReplace = {}
        do { let value = state(await updates().update(MCPCall(stopped: { true }))); XCTAssertEqual(value, "failed") }
        onReplace = { [unowned self] in open = true }
        do { let value = state(await updates().update(call)); XCTAssertEqual(value, "waiting") }
        open = false
        onReplace = { [unowned self] in installed = build("1.2.0") }
        do { let value = state(await updates().update(call)); XCTAssertEqual(value, "installed") }
        installed = Build(version: Version("1.1.0")!, number: 11)
        onReplace = { [unowned self] in installed = build("1.3.0") }
        do { let value = state(await updates().update(call)); XCTAssertEqual(value, "failed") }
        XCTAssertEqual(replaced, 0)
    }
}
