// A stand-in for AppModel with example rules, so the real panel can be drawn without touching the keyboard.
import AppKit
import OopsCore

@MainActor final class AppModel: ObservableObject {
    struct AppInfo: Identifiable, Equatable { let id: String; let name: String }
    static var isEmpty = false
    let layouts = [Layout(id: "en", name: "ABC", language: "en"), Layout(id: "ru", name: "Russian", language: "ru")]
    @Published var rules = isEmpty ? [] : [
        Rule(app: "dev.warp.Warp-Stable", name: "Warp", layout: "en"),
        Rule(app: "com.apple.dt.Xcode", name: "Xcode", layout: "en"),
        Rule(app: "com.apple.Notes", name: "Notes", layout: "ru"),
    ]
    @Published var autoLaunch = true
    @Published var autoUpdate = true
    var message: String?
    var updateNote: String?
    let canUpdate = false
    let front: AppInfo? = AppInfo(id: "dev.warp.Warp-Stable", name: "Warp")
    var currentLayout: Layout? { layouts[0] }
    var activeRule: Rule? { rules.first }
    var suggestions: [AppInfo] { [] }
    func add(_ app: AppInfo) {}
    func chooseApp() {}
    func set(_ layout: String, for rule: Rule) {}
    func remove(_ rule: Rule) {}
}
