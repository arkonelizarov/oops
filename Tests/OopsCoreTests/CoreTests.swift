import Security
import XCTest
@testable import OopsCore

private let en = "layout.en", ru = "layout.ru", ja = "method.ja"

/// A pretend Mac: it does what the keeper says and reports the change back, as macOS does.
private struct Mac {
    var keeper: Keeper
    var s = Keeper.Situation(now: 100, current: ru, installed: [en, ru, ja], latin: [en])
    var selected: [String] = []
    var last = Keeper.Action.nothing

    init(_ rules: [String: String], current: String = ru, free: String? = nil) {
        keeper = Keeper(rules: rules, free: free)
        s.current = current
    }

    mutating func open(_ app: String?) { obey(keeper.activated(app, s)) }
    mutating func press(_ layout: String) { s.current = layout; obey(keeper.layoutChanged(s)) }
    mutating func wait(_ time: TimeInterval) { s.now += time; obey(keeper.check(s)) }
    mutating func set(_ rules: [String: String]) { obey(keeper.rulesChanged(rules, s)) }

    private mutating func obey(_ action: Keeper.Action) {
        last = action
        guard case .select(let layout) = action else { return }
        selected.append(layout)
        s.current = layout
        _ = keeper.layoutChanged(s)
    }
}

final class KeeperTests: XCTestCase {
    func testAppWithARuleGetsItsLayout() {
        var mac = Mac(["warp": en])
        mac.open("telegram")
        XCTAssertEqual(mac.selected, [])
        mac.open("warp")
        XCTAssertEqual(mac.selected, [en])
    }

    func testNothingIsSwitchedWhenTheLayoutIsAlreadyRight() {
        var mac = Mac(["warp": en], current: en)
        mac.open("warp")
        XCTAssertEqual(mac.selected, [])
        XCTAssertEqual(mac.last, .nothing)
    }

    func testSwitchByHandIsUndoneInAnAppWithARule() {
        var mac = Mac(["warp": en], current: en)
        mac.open("warp")
        mac.press(ru)
        XCTAssertEqual(mac.s.current, en)
    }

    func testSwitchByHandStaysInOtherApps() {
        var mac = Mac(["warp": en], current: en)
        mac.open("telegram")
        mac.press(ru)
        mac.wait(5)
        XCTAssertEqual(mac.s.current, ru)
        XCTAssertEqual(mac.selected, [])
    }

    func testOtherAppsGetTheirLayoutBack() {
        var mac = Mac(["warp": en, "word": ru], current: ja)
        mac.open("telegram")
        mac.open("warp")
        mac.open("word")
        mac.press(en)
        XCTAssertEqual(mac.s.current, ru)
        mac.open("notes")
        XCTAssertEqual(mac.s.current, ja)
    }

    func testStartingInsideAnAppWithARuleKeepsTheLayoutForOtherApps() {
        var mac = Mac(["warp": en])
        mac.open("warp")
        XCTAssertEqual(mac.s.current, en)
        mac.open("notes")
        XCTAssertEqual(mac.s.current, ru)
    }

    func testLateSwitchAfterQuickCmdTabIsPutRight() {
        var mac = Mac(["warp": en])
        mac.open("telegram")
        mac.open("warp")
        mac.open("telegram")
        mac.press(en) // Warp's layout arrives when Telegram is already in front.
        XCTAssertEqual(mac.s.current, ru)
        XCTAssertEqual(mac.keeper.free, ru)
        mac.open("warp")
        mac.press(ru) // And the other way round.
        XCTAssertEqual(mac.s.current, en)
    }

    func testUserCanSwitchSoonAfterComingBack() {
        var mac = Mac(["warp": en])
        mac.open("warp")
        mac.open("telegram")
        mac.wait(0.6)
        XCTAssertEqual(mac.last, .nothing)
        mac.press(en)
        XCTAssertEqual(mac.s.current, en)
        XCTAssertEqual(mac.keeper.free, en)
    }

    func testSystemSettingForDocumentsIsNotDoubled() {
        var mac = Mac(["warp": en])
        mac.s.systemRemembers = true
        mac.open("telegram")
        mac.open("warp")
        XCTAssertEqual(mac.s.current, en)
        mac.press(ru) // macOS restores the document's layout after we switched.
        XCTAssertEqual(mac.s.current, en)
        mac.open("telegram")
        XCTAssertEqual(mac.selected, [en, en], "macOS brings back the layout of other apps itself")
    }

    func testPasswordFieldWaitsForARussianRule() {
        var mac = Mac(["word": ru], current: en)
        mac.s.isSecure = true
        mac.open("word")
        XCTAssertEqual(mac.last, .wait)
        XCTAssertEqual(mac.selected, [])
        mac.s.isSecure = false
        mac.wait(0.25)
        XCTAssertEqual(mac.s.current, ru)
    }

    func testPasswordFieldDoesNotStopAnEnglishRule() {
        var mac = Mac(["warp": en])
        mac.s.isSecure = true
        mac.open("warp")
        XCTAssertEqual(mac.s.current, en)
    }

    func testLayoutForcedByAPasswordFieldIsNotRemembered() {
        var mac = Mac(["warp": en])
        mac.open("safari")
        mac.s.isSecure = true
        mac.press(en)
        XCTAssertEqual(mac.keeper.free, ru)
    }

    func testFreeLayoutComesBackAfterAPasswordField() {
        var mac = Mac(["warp": en])
        mac.open("warp")
        mac.s.isSecure = true
        mac.open("safari")
        mac.wait(10)
        XCTAssertEqual(mac.last, .wait)
        mac.s.isSecure = false
        mac.wait(0.25)
        XCTAssertEqual(mac.s.current, ru)
    }

    func testRaycastOnTopCanUseAnyLayout() {
        var mac = Mac(["warp": en], current: en)
        mac.open("warp")
        mac.s.isPanelOpen = true
        mac.press(ru)
        XCTAssertEqual(mac.s.current, ru)
        XCTAssertEqual(mac.last, .wait)
        mac.s.isPanelOpen = false
        mac.wait(0.25)
        XCTAssertEqual(mac.s.current, en)
    }

    func testDoesNotFightAnotherAppForever() {
        var mac = Mac(["warp": en], current: en)
        mac.open("warp")
        for _ in 0..<50 { mac.press(ru) }
        XCTAssertEqual(mac.selected.count, Keeper.maxCorrections)
        XCTAssertEqual(mac.last, .wait)
        mac.wait(1)
        XCTAssertEqual(mac.s.current, en)
    }

    func testRuleWorksAtOnceForTheAppInFront() {
        var mac = Mac([:])
        mac.open("warp")
        mac.set(["warp": en])
        XCTAssertEqual(mac.s.current, en)
        mac.set([:])
        XCTAssertEqual(mac.s.current, ru, "Without the rule, the old layout is back")
    }

    func testMissingLayoutMeansNoRule() {
        var mac = Mac(["warp": "layout.removed"])
        mac.open("warp")
        XCTAssertEqual(mac.selected, [])
        mac.press(en)
        XCTAssertEqual(mac.s.current, en)
    }

    func testMissingFreeLayoutIsForgotten() {
        var mac = Mac(["warp": en], current: ja)
        mac.open("warp")
        mac.s.installed.remove(ja)
        mac.open("telegram")
        XCTAssertEqual(mac.s.current, en)
        XCTAssertEqual(mac.keeper.free, en)
    }

    func testFreeLayoutSurvivesARestartInsideAnAppWithARule() {
        var mac = Mac(["warp": en], current: en, free: ru)
        mac.open("warp")
        mac.open("telegram")
        XCTAssertEqual(mac.s.current, ru)
    }

    func testOldFreeLayoutDoesNotReplaceTheOneInUse() {
        var mac = Mac(["warp": en], current: ja, free: ru)
        mac.open("telegram")
        XCTAssertEqual(mac.s.current, ja)
        mac.open("warp")
        mac.open("telegram")
        XCTAssertEqual(mac.s.current, ja)
    }

    func testFreeLayoutComesBackWhenTheLayoutOfTheRuleIsRemoved() {
        var mac = Mac(["warp": en])
        mac.open("warp")
        mac.s.installed = [ru, ja]
        mac.press(ja) // macOS picks some other layout.
        XCTAssertEqual(mac.s.current, ru)
        XCTAssertEqual(mac.keeper.free, ru)
    }

    func testLateSwitchCountsAsTheUsersOnlyAfterSettling() {
        var mac = Mac(["warp": en])
        mac.open("warp")
        mac.open("telegram")
        mac.wait(Keeper.settling - 0.01)
        mac.press(en)
        XCTAssertEqual(mac.s.current, ru)
        mac.wait(0.02)
        mac.press(en)
        XCTAssertEqual(mac.s.current, en)
    }

    /// Whatever happens, an app with a rule ends up in its layout, and nothing is ever selected that macOS would refuse.
    func testRandomEventsNeverBeatARule() {
        var random = Random.fresh()
        for _ in 0..<500 {
            let rules = ["warp": en, "word": ru]
            var mac = Mac(rules, current: [en, ru, ja].randomElement(using: &random)!)
            for _ in 0..<40 {
                let count = mac.selected.count
                switch Int.random(in: 0..<5, using: &random) {
                case 0: mac.open(["warp", "word", "notes", nil].randomElement(using: &random)!)
                case 1: mac.press((mac.s.isSecure ? [en] : [en, ru, ja]).randomElement(using: &random)!)
                case 2: mac.s.isSecure.toggle()
                case 3: mac.s.isPanelOpen.toggle()
                default: mac.wait(.random(in: 0...1, using: &random))
                }
                if mac.s.isSecure { XCTAssertTrue(mac.selected.dropFirst(count).allSatisfy { $0 == en }, random.note) }
            }
            (mac.s.isSecure, mac.s.isPanelOpen) = (false, false)
            mac.wait(1)
            if let app = mac.keeper.front, let layout = rules[app] { XCTAssertEqual(mac.s.current, layout, random.note) }
        }
    }

    func testAppWithoutABundleID() {
        var mac = Mac(["warp": en])
        mac.open("warp")
        mac.open(nil)
        XCTAssertEqual(mac.s.current, ru)
    }
}

final class LayoutTests: XCTestCase {
    private let birmanRu = Layout(id: "a", name: "Russian – Ilya Birman Typography", language: "ru")
    private let birmanEn = Layout(id: "b", name: "English – Ilya Birman Typography", language: "en")
    private let abc = Layout(id: "c", name: "ABC", language: "en")
    private let german = Layout(id: "d", name: "German", language: "de")

    func testChoices() {
        XCTAssertEqual(Layout.choices([birmanRu, german, birmanEn, abc]), [birmanEn, abc, birmanRu])
    }

    func testShortNames() {
        XCTAssertTrue(Layout.haveShortNames([birmanEn, birmanRu]))
        XCTAssertFalse(Layout.haveShortNames([birmanEn, abc, birmanRu]))
    }

    func testRulesSurviveSaving() throws {
        let rules = [Rule(app: "dev.warp", name: "Warp", layout: "b")]
        XCTAssertEqual(try JSONDecoder().decode([Rule].self, from: JSONEncoder().encode(rules)), rules)
        XCTAssertEqual(Rule.table(rules), ["dev.warp": "b"])
    }

    /// As every version since 0.1.0 has written them.
    func testRulesOfAnEarlierVersionAreRead() {
        let saved = Data(#"[{"app":"dev.warp","name":"Warp","layout":"com.apple.keylayout.ABC"}]"#.utf8)
        let store = FakeStore(["rules": saved])
        XCTAssertEqual(Rule.load(from: store), [Rule(app: "dev.warp", name: "Warp", layout: "com.apple.keylayout.ABC")])
        XCTAssertEqual(Array(store.values.keys), ["rules"])
    }

    func testDamagedRulesArePutAsideAndNeverOverwritten() {
        let store = FakeStore()
        XCTAssertEqual(Rule.load(from: store), [])
        XCTAssertTrue(store.values.isEmpty, "no rules yet is no damage")

        let damaged: [NSObject] = ["", "{}", "[{\"app\":1}]", "[{\"app\":\"a\"}]"].map { Data($0.utf8) as NSData } + ["not data" as NSString]
        for (number, saved) in damaged.enumerated() {
            store.set(saved, forKey: "rules")
            XCTAssertEqual(Rule.load(from: store), [])
            XCTAssertNil(store.values["rules"])
            XCTAssertEqual(store.values[Rule.damaged] as? Bool, true)
            for (earlier, saved) in damaged.prefix(number + 1).enumerated() {
                XCTAssertEqual(store.values["damagedRules\(earlier + 1)"] as? NSObject, saved)
            }
        }
        // Once the user has been told, the next start says nothing.
        store.removeObject(forKey: Rule.damaged)
        XCTAssertEqual(Rule.load(from: store), [])
        XCTAssertNil(store.values[Rule.damaged])
    }

    func testRandomRulesAreReadOrPutAside() throws {
        let good = try JSONEncoder().encode([Rule(app: "a", name: "A", layout: "b"), Rule(app: "c", name: "C", layout: "d")])
        var random = Random.fresh()
        for _ in 0..<2000 { 
            let saved = random.damage(good), store = FakeStore(["rules": saved])
            let rules = Rule.load(from: store)
            XCTAssertLessThanOrEqual(rules.count, 2, random.note)
            XCTAssertEqual((store.values["rules"] ?? store.values["damagedRules1"]) as? Data, saved, random.note)
            XCTAssertTrue(rules.isEmpty || store.values["rules"] != nil, random.note)
        }
    }

    func testVersions() throws {
        XCTAssertTrue(Version("0.9")! < Version("v0.10")!)
        XCTAssertEqual(Version("v0.2"), Version("0.2.0"))
        XCTAssertFalse(Version("0.2.3")! < Version("0.2.3")!)
        XCTAssertFalse(Version("0.2.3")! < Version("0.2.2")!)
        for text in ["new", "", "v", "1.", ".1", "1..2", "-1", "1.2.3.4.5", "1.2-beta", "99999999999999999999"] { XCTAssertNil(Version(text), text) }
    }
}

final class SearchTests: XCTestCase {
    private let apps = ["Google Chrome", "Telegram", "Warp", "Заметки", "Xcode"]
    private func find(_ text: String) -> [String] { Search.filter(apps, text) { $0 } }

    func testFindsByPartOfTheName() {
        XCTAssertEqual(find("chr"), ["Google Chrome"])
        XCTAssertEqual(find(" WARP "), ["Warp"])
        XCTAssertEqual(find(""), apps)
        XCTAssertEqual(find("photoshop"), [])
    }

    func testWordStartsComeFirst() {
        XCTAssertEqual(Search.filter(["Telegram", "Grammar", "Big Gram"], "gram") { $0 }, ["Grammar", "Big Gram", "Telegram"])
    }

    func testFindsInTheWrongLayout() {
        XCTAssertEqual(find("цфкз"), ["Warp"])
        XCTAssertEqual(find("pfvtn"), ["Заметки"])
    }
}

final class RecommendedTests: XCTestCase {
    func testTerminalsAndEditorsComeFirst() {
        let (recommended, others) = Recommended.split(["com.apple.Notes", "com.apple.dt.Xcode", "com.apple.Safari", "dev.warp.Warp-Stable", "com.apple.Terminal"]) { $0 }
        XCTAssertEqual(recommended, ["com.apple.Terminal", "dev.warp.Warp-Stable", "com.apple.dt.Xcode"])
        XCTAssertEqual(others, ["com.apple.Notes", "com.apple.Safari"])
    }

    func testNothingToRecommend() {
        let (recommended, others) = Recommended.split(["com.apple.Notes"]) { $0 }
        XCTAssertEqual(recommended, [])
        XCTAssertEqual(others, ["com.apple.Notes"])
    }

    func testRecommendedAppsStartInEnglish() {
        let ru = Layout(id: "ru", name: "Russian", language: "ru")
        let us = Layout(id: "us", name: "U.S.", language: "en"), abc = Layout(id: "abc", name: "ABC", language: "en")
        func start(_ app: String, _ current: Layout?, _ layouts: [Layout]) -> Layout? { Recommended.layout(for: app, current: current, from: layouts) }
        XCTAssertEqual(start("com.apple.Terminal", ru, [ru, us, abc]), us)
        XCTAssertEqual(start("com.apple.Terminal", abc, [ru, us, abc]), abc)
        XCTAssertEqual(start("com.apple.Terminal", nil, [ru, us]), us)
        XCTAssertEqual(start("com.apple.Terminal", ru, [ru]), ru)
        XCTAssertEqual(start("com.apple.Notes", ru, [us, ru]), ru)
        XCTAssertNil(start("com.apple.Terminal", nil, []))
    }

    func testNoAppIsListedTwice() { XCTAssertEqual(Set(Recommended.apps).count, Recommended.apps.count) }
}

private final class FakeStore: SettingsStore {
    var values: [String: Any]
    /// A key that cannot be written.
    var broken: String?
    init(_ values: [String: Any] = [:]) { self.values = values }
    func object(forKey key: String) -> Any? { values[key] }
    func set(_ value: Any?, forKey key: String) { if key != broken { values[key] = value } }
    func removeObject(forKey key: String) { values[key] = nil }
}

private final class FakeItem: LoginItem {
    var state: LoginItemState
    /// What macOS makes of `turnOn`, and whether it reports an error.
    var answer = LoginItemState.on, fails = false, calls = 0
    init(_ state: LoginItemState) { self.state = state }
    func turnOn() throws { calls += 1; state = answer; if fails { throw OopsError("No") } }
    func turnOff() throws { calls += 1; if fails { throw OopsError("No") }; state = .off }
}

final class AutoLaunchTests: XCTestCase {
    func testTurnsOnAndOff() {
        let item = FakeItem(.off)
        XCTAssertNil(AutoLaunch.set(true, item, app: "Oops"))
        XCTAssertEqual(item.state, .on)
        XCTAssertNil(AutoLaunch.set(true, item, app: "Oops"))
        XCTAssertNil(AutoLaunch.set(false, item, app: "Oops"))
        XCTAssertEqual(item.state, .off)
        XCTAssertNil(AutoLaunch.set(false, item, app: "Oops"))
        XCTAssertEqual(item.calls, 4, "turned on anew the second time")
    }

    func testSaysWhereToAllowIt() {
        for fails in [false, true] {
            let item = FakeItem(.needsApproval)
            item.answer = .needsApproval
            item.fails = fails
            XCTAssertEqual(AutoLaunch.set(true, item, app: "Oops"), "Allow Oops in System Settings → General → Login Items.")
        }
    }

    func testSaysWhenMacOSRefuses() {
        let off = FakeItem(.off), on = FakeItem(.on)
        off.answer = .off
        on.fails = true
        XCTAssertEqual(AutoLaunch.set(true, off, app: "Oops"), "Could not change Auto-launch.")
        off.fails = true
        XCTAssertEqual(AutoLaunch.set(true, off, app: "Oops"), "Could not change Auto-launch.")
        XCTAssertEqual(AutoLaunch.set(false, on, app: "Oops"), "Could not change Auto-launch.")
    }
}

final class AutoLaunchAtStartTests: XCTestCase {
    func testTurnedOnOnceAndThenLeftAlone() {
        let store = FakeStore()
        XCTAssertTrue(AutoLaunch.turnsOnAtStart(store, after: .nothing, isReadOnly: false))
        // An update starts Oops again, just as a restart does.
        for choice in [true, false] {
            store.set(choice, forKey: "autoLaunch")
            XCTAssertFalse(AutoLaunch.turnsOnAtStart(store, after: .nothing, isReadOnly: false))
        }
    }

    func testNotTurnedOnWhenNobodyKnows() {
        XCTAssertFalse(AutoLaunch.turnsOnAtStart(FakeStore(), after: .failed, isReadOnly: false), "the old choice could not be read over yet")
        let new = FakeStore()
        XCTAssertEqual(Move.settings(from: FakeStore(["autoLaunch": true]), to: new), .moved)
        XCTAssertFalse(AutoLaunch.turnsOnAtStart(new, after: .moved, isReadOnly: false), "0.2.0 did not notice when it was turned off")
    }
}

final class SignatureTests: XCTestCase {
    func testChecksEverything() {
        let text = Signature.requirement(identifier: "com.example.app", team: "ABCDE12345")
        var requirement: SecRequirement?
        XCTAssertEqual(SecRequirementCreateWithString(text as CFString, [], &requirement), errSecSuccess)
        XCTAssertFalse(text.contains(" or "))
        for part in ["anchor apple generic", "identifier \"com.example.app\"", "subject.OU] = \"ABCDE12345\"", "1.2.840.113635.100.6.2.6", "notarized"] {
            XCTAssertTrue(text.contains(part))
        }
    }

    func testAnotherAppFromAppleIsRefused() throws {
        var code: SecStaticCode?, requirement: SecRequirement?
        let app = URL(filePath: "/System/Applications/Calculator.app")
        XCTAssertEqual(SecStaticCodeCreateWithPath(app as CFURL, [], &code), errSecSuccess)
        for name in ["com.example.app", "com.apple.calculator"] {
            let text = Signature.requirement(identifier: name, team: "ABCDE12345")
            XCTAssertEqual(SecRequirementCreateWithString(text as CFString, [], &requirement), errSecSuccess)
            XCTAssertNotEqual(SecStaticCodeCheckValidity(try XCTUnwrap(code), [], requirement), errSecSuccess)
        }
    }
}

final class MoveTests: XCTestCase {
    private let mark = "updatesQuietly"

    func testMovesOnce() {
        let old = FakeStore(["rules": Data([1, 2]), "free": "ru", "autoUpdate": false, "autoLaunch": false, mark: true, "leftLogin": false, "other": 1])
        let new = FakeStore()
        XCTAssertEqual(Move.settings(from: old, to: new), .moved)
        XCTAssertEqual(new.values["rules"] as? Data, Data([1, 2]))
        XCTAssertEqual(new.values["free"] as? String, "ru")
        XCTAssertEqual(new.values["autoUpdate"] as? Bool, false)
        XCTAssertEqual(Array(old.values.keys), ["other"])
        // An old copy that is opened again must not undo what was changed since.
        old.values = ["free": "en"]
        XCTAssertEqual(Move.settings(from: old, to: new), .nothing)
        XCTAssertEqual(new.values["free"] as? String, "ru")
    }

    /// Nothing saved means that the start turns Auto-launch on, as after a first installation.
    func testAutoLaunchComesBackOnlyIfItWasSurelyOn() {
        for (saved, isExact, expected, isUnknown) in [(true, true, nil, false), (true, false, false, true),
                                                      (false, true, false, false), (false, false, false, false)] as [(Bool, Bool, Bool?, Bool)] {
            let old = FakeStore(["autoLaunch": saved]), new = FakeStore()
            if isExact { old.values[mark] = true }
            XCTAssertEqual(Move.settings(from: old, to: new), .moved)
            XCTAssertEqual(new.values["autoLaunch"] as? Bool, expected)
            XCTAssertEqual(new.values[Move.unknownLogin] as? Bool ?? false, isUnknown)
        }
    }

    func testAFailureLosesNothingAndIsTriedAgain() {
        let old = FakeStore(["rules": Data([1]), "free": "ru"]), new = FakeStore()
        new.broken = "rules"
        XCTAssertEqual(Move.settings(from: old, to: new), .failed)
        XCTAssertEqual(old.values.count, 2)
        new.broken = nil
        XCTAssertEqual(Move.settings(from: old, to: new), .moved)
        XCTAssertEqual(new.values["rules"] as? Data, Data([1]))
        XCTAssertTrue(old.values.isEmpty)
    }

    func testANewInstallHasNothingToMove() {
        let new = FakeStore()
        XCTAssertEqual(Move.settings(from: FakeStore(), to: new), .nothing)
        XCTAssertNil(new.values["autoLaunch"])
    }
}

final class IdleTests: XCTestCase {
    func testAnUpdateWaitsForTheWindow() {
        XCTAssertTrue(Idle.mayRestart(isWindowOpen: false, untouched: 0, isAsking: false))
        XCTAssertFalse(Idle.mayRestart(isWindowOpen: true, untouched: 299, isAsking: false))
        XCTAssertTrue(Idle.mayRestart(isWindowOpen: true, untouched: 300, isAsking: false))
    }

    func testAnUpdateNeverInterruptsAQuestion() {
        XCTAssertFalse(Idle.mayRestart(isWindowOpen: false, untouched: 9999, isAsking: true))
        XCTAssertFalse(Idle.mayRestart(isWindowOpen: true, untouched: 9999, isAsking: true))
    }
}

final class ReleaseTests: XCTestCase {
    private let page = "https://github.com/a/b/releases/tag/v0.2.0"
    private func release(_ location: String?, status: Int = 302) throws -> Release { try Release(status: status, location: location, repository: "a/b") }

    func testReadsTheVersionAndMakesTheAddressItself() throws {
        XCTAssertEqual(try Release.latest(of: "a/b").absoluteString, "https://github.com/a/b/releases/latest")
        let good = try release(page)
        XCTAssertEqual(good.version, Version("0.2.0"))
        XCTAssertEqual(good.zip.absoluteString, "https://github.com/a/b/releases/download/v0.2.0/Oops.zip")
    }

    func testRefusesAnyOtherPage() {
        for location in [nil, "", "/a/b/releases/tag/v0.2.0", "http://github.com/a/b/releases/tag/v0.2.0", "https://example.com/a/b/releases/tag/v0.2.0",
                         "https://github.com.example.com/a/b/releases/tag/v0.2.0", "https://github.com@example.com/a/b/releases/tag/v0.2.0",
                         "https://github.com:444/a/b/releases/tag/v0.2.0", "https://github.com/x/b/releases/tag/v0.2.0",
                         "https://github.com/a/x/releases/tag/v0.2.0", "https://github.com/a/b/releases", "https://github.com/a/b/releases/tag/",
                         "https://github.com/a/b/releases/tag/0.2.0", page + "/", page + "/x", page + "/../v9", page + "?x=1", page + "#x", page + " "] {
            XCTAssertThrowsError(try release(location), location ?? "nothing")
        }
        for version in ["", "latest", "v1", "1", "1.0", "1.0.0.0", "1.", "1..2", "-1", "+1", "01.2", "1.2-beta", "1.2.3.4.5", "١.٢", "99999999999999999999"] {
            XCTAssertThrowsError(try release("https://github.com/a/b/releases/tag/v" + version), version)
        }
        for status in [200, 301, 303, 307, 403, 404, 500] { XCTAssertThrowsError(try release(page, status: status), "\(status)") }
    }

    func testTheSizeMustBeKnownAndWithinTheLimit() throws {
        XCTAssertEqual(try Release.size("1"), 1)
        XCTAssertEqual(try Release.size("\(Release.maxSize)"), Release.maxSize)
        for length in [nil, "", "0", "-5", "many", "1.5", "5, 5", "\(Release.maxSize + 1)", "99999999999999999999"] {
            XCTAssertThrowsError(try Release.size(length), length ?? "nothing")
        }
    }

    /// Any answer is either exactly the page of a release or refused.
    func testRandomAnswersAreReadOrRefused() {
        var random = Random.fresh(), read = 0
        for _ in 0..<5000 {
            let location = String(decoding: random.damage(Data(page.utf8)), as: UTF8.self)
            guard let release = try? release(location) else { continue }
            read += 1
            XCTAssertEqual(location, "https://github.com/a/b/releases/tag/v\(release.version)", random.note)
            XCTAssertEqual(release.zip.absoluteString, "https://github.com/a/b/releases/download/v\(release.version)/Oops.zip", random.note)
        }
        XCTAssertGreaterThan(read, 0, random.note)
    }

    func testStopsReadingAnAnswerThatIsTooLong() async throws {
        let exact = AsyncStream<UInt8> { for byte in 1...3 { $0.yield(UInt8(byte)) }; $0.finish() }
        let data = try await Data(exact, limit: 3)
        XCTAssertEqual(data, Data([1, 2, 3]))

        // Without the limit, this would never end.
        let endless = AsyncStream<UInt8> { 0 }
        do {
            _ = try await Data(endless, limit: 3)
            XCTFail("It must stop")
        } catch is OopsError {}
    }

    func testReadsTheVersionFromTheDiskEveryTime() throws {
        let app = FileManager.default.temporaryDirectory.appending(path: "OopsTests-\(UUID().uuidString).app")
        defer { try? FileManager.default.removeItem(at: app) }
        try FileManager.default.createDirectory(at: app.appending(path: "Contents"), withIntermediateDirectories: true)
        XCTAssertNil(Release.version(of: app))
        for version in ["0.2.0", "0.1.0"] {
            let info = try PropertyListSerialization.data(fromPropertyList: ["CFBundleShortVersionString": version], format: .xml, options: 0)
            try info.write(to: app.appending(path: "Contents/Info.plist"))
            XCTAssertEqual(Release.version(of: app), Version(version))
        }
    }
}

final class BuildTests: XCTestCase {
    private func build(_ version: String, _ number: Int) -> Build { Build(version: Version(version)!, number: number) }

    func testIsWrittenAsAppleDoes() {
        XCTAssertEqual(build("1.0.2", 10).description, "1.0.2 (10)")
        XCTAssertEqual(Build(info: ["CFBundleShortVersionString": "1.0.2", "CFBundleVersion": "10"]), build("1.0.2", 10))
        for number in ["", "0", "-1", "1.5", "010", "ten", " 10"] {
            XCTAssertNil(Build(info: ["CFBundleShortVersionString": "1.0.2", "CFBundleVersion": number]), number)
        }
        XCTAssertNil(Build(info: ["CFBundleShortVersionString": "1.0.2"]))
        XCTAssertNil(Build(info: ["CFBundleVersion": "10"]))
    }

    func testANewerBuildIsNewerInBoth() {
        let installed = build("1.0.2", 10)
        XCTAssertTrue(build("1.0.3", 11).isNewer(than: installed))
        XCTAssertTrue(build("1.1.0", 12).isNewer(than: installed))
        for other in [build("1.0.3", 10), build("1.0.3", 9), build("1.0.2", 11), build("1.0.2", 10), build("1.0.1", 11)] {
            XCTAssertFalse(other.isNewer(than: installed), other.description)
        }
    }

    func testTheNewestTakesTheLargerOfEach() {
        XCTAssertEqual(Build.newest(build("1.0.2", 10), build("1.0.1", 11)), build("1.0.2", 11))
    }
}

final class ReopenTests: XCTestCase {
    /// The program that Claude talks to has the same name, and is not the app. Tried on lines of text, so no program starts.
    func testDoesNotTakeClaudesProgramForTheApp() throws {
        let app = "Oops /Applications/Oops.app/Contents/MacOS/Oops"
        let cases: [([String], Bool)] = [
            ([app], true), ([app + " --quietly"], true), ([app + " --mcp"], false), ([], false),
            (["zsh vim Oops", "OopsHelper /Oops"], false), ([app + " --mcp", app], true),
        ]
        for (lines, isThere) in cases {
            let shell = Process(), list = lines.map { "echo '\($0)'" }.joined(separator: "; ")
            shell.executableURL = URL(filePath: "/bin/sh")
            shell.arguments = ["-c", Reopen.isRunning(list: "{ :; \(list.isEmpty ? ":" : list); }")]
            try shell.run()
            shell.waitUntilExit()
            XCTAssertEqual(shell.terminationStatus == 0, isThere, "\(lines)")
        }
    }

    /// Runs the script with a stand-in for `open` that starts Oops only at the given try.
    private func reopen(startsAt start: Int) throws -> (opened: [String], status: Int32?) {
        let folder = FileManager.default.temporaryDirectory.appending(path: "OopsTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let open = folder.appending(path: "open"), log = folder.appending(path: "log"), running = folder.appending(path: "running")
        try """
        #!/bin/sh
        kill -0 "$OLD_COPY" 2>/dev/null && echo "too early" >> '\(log.path)'
        echo "$@" >> '\(log.path)'
        [ "$(wc -l < '\(log.path)')" -lt \(start) ] || touch '\(running.path)'
        """.write(to: open, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: open.path)

        let ending = Process()
        ending.executableURL = URL(filePath: "/bin/sleep")
        ending.arguments = ["0.3"]
        try ending.run()
        let shell = Process()
        shell.executableURL = URL(filePath: "/bin/sh")
        shell.environment = ["OLD_COPY": String(ending.processIdentifier)]
        shell.arguments = ["-c", Reopen.script(open: "'\(open.path)'", isRunning: "test -e '\(running.path)'"),
                           "/My Apps/Oops.app", String(ending.processIdentifier), "--quietly"]
        try shell.run()
        let status = status(of: shell)
        let lines = try String(contentsOf: log, encoding: .utf8).split(separator: "\n").map(String.init)
        return (lines, status)
    }

    func testOpensTheNewCopyOnceAfterTheOldOneIsGone() throws {
        let result = try reopen(startsAt: 1)
        XCTAssertEqual(result.opened, ["-g /My Apps/Oops.app --args --quietly"])
        XCTAssertEqual(result.status, 0)
    }

    func testOpensAgainIfTheFirstTimeNothingStarted() throws {
        let result = try reopen(startsAt: 2)
        XCTAssertEqual(result.opened.count, 2)
        XCTAssertEqual(result.status, 0)
    }
}

final class CopyTests: XCTestCase {
    private func start(_ script: String) throws -> (process: Process, copy: Copy) {
        let process = Process(), output = Pipe()
        process.executableURL = URL(filePath: "/bin/sh")
        process.arguments = ["-c", script + "; echo ready; while :; do /bin/sleep 0.1; done"]
        process.standardOutput = output
        try process.run()
        addTeardownBlock { kill(process.processIdentifier, SIGKILL) }
        XCTAssertEqual(output.fileHandleForReading.readData(ofLength: 5), Data("ready".utf8))
        return (process, try XCTUnwrap(Copy(pid: process.processIdentifier)))
    }

    func testTheCopyStartedLastStays() {
        let first = Copy(pid: 900, started: 1), second = Copy(pid: 50, started: 2), third = Copy(pid: 60, started: 2)
        XCTAssertEqual(first.toQuit(among: []), [])
        XCTAssertEqual(first.toQuit(among: [first]), [], "macOS lists this copy too")
        XCTAssertEqual(second.toQuit(among: [first, second]), [first])
        XCTAssertNil(first.toQuit(among: [first, second]))
        // Whatever they see of each other, in any order, exactly one stays.
        let all = [first, second, third]
        for copies in [all, all.reversed(), [second, third, first]] {
            XCTAssertEqual(copies.filter { $0.toQuit(among: copies) != nil }, [third])
        }
        XCTAssertEqual(third.toQuit(among: all), [first, second])
    }

    func testReadsWhenAProcessWasStarted() throws {
        let first = try start(":").copy, second = try start(":").copy
        XCTAssertEqual(second.toQuit(among: [first, second]), [first])
        XCTAssertNil(first.toQuit(among: [first, second]))
        XCTAssertTrue(first.isRunning)
        XCTAssertFalse(Copy(pid: first.pid, started: first.started - 1).isRunning, "another process with the same number")
        XCTAssertNil(Copy(pid: 1), "not of this person")
    }

    func testAsksFirstAndForcesOnlyWhatStays() throws {
        let polite = try start(":").copy, stubborn = try start("trap '' TERM").copy
        var forced: [Copy] = []
        XCTAssertTrue(Copy.quit([polite, stubborn], patience: .milliseconds(500), ask: { kill($0.pid, SIGTERM) }, force: {
            forced.append($0)
            kill($0.pid, SIGKILL)
        }))
        XCTAssertEqual(forced, [stubborn])
        XCTAssertFalse(polite.isRunning || stubborn.isRunning)
        XCTAssertTrue(Copy.quit([], ask: { _ in XCTFail() }, force: { _ in XCTFail() }))
    }

    func testDoesNotWaitForever() throws {
        let copy = try start(":").copy, begin = ContinuousClock.now
        XCTAssertFalse(Copy.quit([copy], patience: .milliseconds(200), ask: { _ in }, force: { _ in }))
        XCTAssertLessThan(ContinuousClock.now - begin, .seconds(4))
    }
}

final class PlaceTests: XCTestCase {
    private func hdiutil(_ arguments: String...) throws {
        let tool = Process()
        tool.executableURL = URL(filePath: "/usr/bin/hdiutil")
        tool.arguments = arguments + ["-quiet"]
        try tool.run()
        XCTAssertEqual(status(of: tool), 0, arguments[0])
    }

    /// A small image, opened inside a temporary folder and without Finder.
    func testKnowsADiskImage() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "OopsTests-\(UUID().uuidString)")
        let app = folder.appending(path: "source/Some.app"), image = folder.appending(path: "Some.dmg"), disk = folder.appending(path: "disk")
        defer { try? FileManager.default.removeItem(at: folder) }
        for new in [app, disk] { try FileManager.default.createDirectory(at: new, withIntermediateDirectories: true) }
        XCTAssertFalse(Place.isReadOnly(app))
        XCTAssertFalse(Place.isReadOnly(folder.appending(path: "nowhere")))
        try hdiutil("create", "-fs", "HFS+", "-srcfolder", app.deletingLastPathComponent().path, image.path)
        try hdiutil("attach", image.path, "-readonly", "-nobrowse", "-noautoopen", "-mountpoint", disk.path)
        defer { try? hdiutil("detach", disk.path, "-force") }
        XCTAssertTrue(Place.isReadOnly(disk.appending(path: "Some.app")))
    }

    func testAStartFromADiskImageDoesNotCountAsTheFirst() {
        let store = FakeStore()
        XCTAssertFalse(AutoLaunch.turnsOnAtStart(store, after: .nothing, isReadOnly: true))
        XCTAssertTrue(store.values.isEmpty)
        XCTAssertTrue(AutoLaunch.turnsOnAtStart(store, after: .nothing, isReadOnly: false))
        store.set(false, forKey: "autoLaunch")
        for isReadOnly in [true, false] { XCTAssertFalse(AutoLaunch.turnsOnAtStart(store, after: .nothing, isReadOnly: isReadOnly)) }
    }

    func testTurningItOnFromADiskImageCountsOnlyAfterTheMove() {
        for earlier in [nil, true, false] as [Bool?] {
            let store = FakeStore([Move.unknownLogin: true])
            store.values["autoLaunch"] = earlier
            AutoLaunch.remember(true, in: store, isReadOnly: true)
            XCTAssertFalse(AutoLaunch.turnsOnAtStart(store, after: .nothing, isReadOnly: true))
            XCTAssertTrue(AutoLaunch.turnsOnAtStart(store, after: .nothing, isReadOnly: false), "a new login item is needed")
            XCTAssertNil(store.values[Move.unknownLogin])

            AutoLaunch.remember(false, in: store, isReadOnly: true)
            XCTAssertFalse(AutoLaunch.turnsOnAtStart(store, after: .nothing, isReadOnly: false), "turned off stays off")
        }
        let store = FakeStore()
        for on in [true, false] {
            AutoLaunch.remember(on, in: store, isReadOnly: false)
            XCTAssertEqual(store.values["autoLaunch"] as? Bool, on)
        }
    }

    func testAsksToBeMovedUnlessThereIsSomethingMoreImportant() {
        XCTAssertEqual(Place.message(nil, app: "Oops", isReadOnly: true), "Move Oops to Applications.")
        XCTAssertEqual(Place.message("Something failed.", app: "Oops", isReadOnly: true), "Something failed.")
        XCTAssertNil(Place.message(nil, app: "Oops", isReadOnly: false))
        XCTAssertEqual(Place.message("Something failed.", app: "Oops", isReadOnly: false), "Something failed.")
    }
}

final class NoticeTests: XCTestCase {
    func testEachNoticeWaitsUntilItWasReallyShown() {
        let store = FakeStore([Rule.damaged: true, Move.unknownLogin: true])
        XCTAssertEqual(Notice.waiting(in: store), Notice.damagedRules)
        Notice.seen(Notice.damagedRules, in: store)
        // The window opens again, from a disk image or after a wrong choice, and says something else.
        for other in [Place.message(nil, app: "Oops", isReadOnly: true), "A language cannot be locked to this app", nil] {
            Notice.seen(other, in: store)
            XCTAssertEqual(Notice.waiting(in: store), Notice.unknownLogin)
        }
        Notice.seen(Notice.unknownLogin, in: store)
        XCTAssertNil(Notice.waiting(in: store))
        XCTAssertTrue(store.values.isEmpty)
    }
}

final class WindowPlaceTests: XCTestCase {
    private let size = CGSize(width: 290, height: 400)
    private let main = WindowPlace.Screen(frame: CGRect(x: 0, y: 0, width: 1440, height: 900), visible: CGRect(x: 0, y: 70, width: 1440, height: 800))
    private let left = WindowPlace.Screen(frame: CGRect(x: -1000, y: 100, width: 1000, height: 700), visible: CGRect(x: -1000, y: 100, width: 1000, height: 675))
    private let corner = CGRect(x: 1142, y: 464, width: 290, height: 400)

    func testHangsUnderTheIcon() {
        let icon = CGRect(x: 1000, y: 870, width: 30, height: 30)
        XCTAssertEqual(WindowPlace.frame(of: size, under: icon, in: [main, left]), CGRect(x: 870, y: 464, width: 290, height: 400))
        // Near an edge it moves inside, on the screen where the icon is.
        XCTAssertEqual(WindowPlace.frame(of: size, under: CGRect(x: 1400, y: 870, width: 30, height: 30), in: [main, left])?.maxX, 1432)
        let other = WindowPlace.frame(of: size, under: CGRect(x: -990, y: 775, width: 30, height: 25), in: [main, left])
        XCTAssertEqual(other, CGRect(x: -992, y: 369, width: 290, height: 400))
    }

    func testAMenuBarThatHidesItselfStillHoldsTheIcon() {
        let whole = WindowPlace.Screen(frame: main.frame, visible: main.frame)
        XCTAssertEqual(WindowPlace.frame(of: size, under: CGRect(x: 1000, y: 876, width: 30, height: 24), in: [whole]),
                       CGRect(x: 870, y: 470, width: 290, height: 400))
        // Hidden above the screen at this moment.
        XCTAssertEqual(WindowPlace.frame(of: size, under: CGRect(x: 1000, y: 901, width: 30, height: 24), in: [whole])?.maxX, 1432)
    }

    func testGoesToTheCornerOfTheMainScreenWithoutAnIcon() {
        let hidden = [nil, .zero, CGRect(x: 1000, y: 870, width: 0, height: 0), CGRect(x: 0, y: 0, width: 30, height: 30),
                      CGRect(x: -5000, y: 870, width: 30, height: 30), CGRect(x: 1000, y: 2000, width: 30, height: 30)] as [CGRect?]
        for icon in hidden {
            XCTAssertNil(WindowPlace.screen(of: icon, in: [main, left]))
            XCTAssertEqual(WindowPlace.frame(of: size, under: icon, in: [main, left]), corner, "\(String(describing: icon))")
        }
        XCTAssertNil(WindowPlace.frame(of: size, under: nil, in: []))
    }

    func testStaysInsideTheScreenAndKeepsItsTop() throws {
        for icon in [nil, CGRect(x: 1425, y: 870, width: 30, height: 30), CGRect(x: 5, y: 870, width: 30, height: 30)] as [CGRect?] {
            for height in stride(from: 50.0, through: 790, by: 20) {
                let frame = try XCTUnwrap(WindowPlace.frame(of: CGSize(width: 290, height: height), under: icon, in: [main]))
                XCTAssertTrue(main.visible.contains(frame), "\(frame)")
                XCTAssertEqual(frame.maxY, 864)
            }
        }
    }
}
