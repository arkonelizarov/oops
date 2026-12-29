// A stand-in for AppModel with example rules, so the real panel can be drawn without touching the keyboard.
import AppKit
import OopsCore

@MainActor final class AppModel: ObservableObject {
    static var isEmpty = false
    static var isOff = false
    let layouts = [Layout(id: "en", name: "ABC", language: "en"), Layout(id: "ru", name: "Russian", language: "ru")]
    @Published var rules = isEmpty ? [] : [
        Rule(app: "com.apple.Terminal", name: "Terminal", layout: "en"),
        Rule(app: "dev.warp.Warp-Stable", name: "Warp", layout: "en"),
        Rule(app: "com.apple.dt.Xcode", name: "Xcode", layout: "en"),
        Rule(app: "com.apple.Notes", name: "Notes", layout: "ru"),
    ]
    @Published var autoLaunch = !isOff
    @Published var autoUpdate = !isOff
    @Published var message = CommandLine.arguments.contains("damaged") ? "Your list of apps could not be read. Please add them again." : CommandLine.arguments.contains("message") ? "Allow Oops in System Settings → General → Login Items." : nil
    var updateNote = CommandLine.arguments.contains("tip-move") ? "Move Oops to Applications to update" : nil
    let front: AppInfo? = AppInfo(id: "com.apple.Terminal", name: "Terminal")
    var currentLayout: Layout? { layouts[0] }
    var activeRule: Rule? { rules.first }
    static var isPicking = false
    /// Only apps that come with macOS and the examples above, so the picture tells nothing about this Mac.
    let choices: [AppInfo]? = isPicking ? {
        let apps = AppList.installed().filter { $0.path?.hasPrefix("/System/") == true || ["dev.warp.Warp-Stable", "com.apple.dt.Xcode"].contains($0.id) }
        let (recommended, others) = Recommended.split(apps) { $0.id }
        return recommended + others
    }() : nil
    @Published var claudeAccess = CommandLine.arguments.contains("claude") || CommandLine.arguments.contains("connect")
    @Published var offersClaudeHelp = CommandLine.arguments.contains("connect")
    func setClaudeAccess(_ on: Bool) {}
    func openClaudeHelp() {}
    func setAutoLaunch(_ on: Bool) {}
    func openList() {}
    func closeList() {}
    func add(_ app: AppInfo) {}
    func chooseApp() {}
    func set(_ layout: String, for rule: Rule) {}
    func remove(_ rule: Rule) {}
}
