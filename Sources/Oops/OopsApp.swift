import Combine
import OopsCore
import SwiftUI

@main
@MainActor
final class OopsApp: NSObject, NSApplicationDelegate {
    private static let shared = OopsApp()
    private let model = AppModel()
    private let motion = LogoMotion()
    private lazy var window = MenuWindow(title: "Oops") { [model] in PanelView(model: model) }
    private var watching: Set<AnyCancellable> = []

    static func main() {
        // First of all: Claude's program gets no icon, no window and no other copy closed.
        switch MCPMode.asked(CommandLine.arguments) {
        case .yes: MCPMode.run { ClaudeMode.app() }
        case .wrongly:
            FileHandle.standardError.write(Data("Oops: --mcp takes no other arguments.\n".utf8))
            exit(64)
        case .no: break
        }
        // With the old identifier macOS takes Oops for another app.
        OneCopy.keep([AppModel.oldBundleID, Bundle.main.bundleIdentifier ?? ""])
        // Only now: the model reads and moves the settings when it is made.
        NSApplication.shared.delegate = shared
        NSApplication.shared.setActivationPolicy(.accessory)
        NSApplication.shared.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = .shortcuts(app: "Oops", closing: window)
        window.onEscape = { [model] in
            defer { model.closeList() }
            return model.choices != nil
        }
        window.onOpen = { [model] in model.windowOpens() }
        window.onClose = { [model] in
            model.closeList()
            model.clearMessage()
        }
        // Both tell about a change just before it happens.
        model.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] in self?.moveLogo() }.store(in: &watching)
        motion.$pose.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.showLogo() }.store(in: &watching)
        model.showWindow = { [window] in window.open() }
        let isQuiet = startedQuietly
        model.start(mayRestart: { [window] in window.mayRestart })
        moveLogo()
        showLogo()
        if !isQuiet { window.openAfterLaunch() }
    }

    /// Opened again from Finder or Spotlight.
    func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
        window.open()
        return false
    }

    /// Opened by macOS at login or by an update, not by a person: no window then.
    private var startedQuietly: Bool {
        if CommandLine.arguments.contains(Updater.quietly) { return true }
        let event = NSAppleEventManager.shared().currentAppleEvent
        return event?.eventID == kAEOpenApplication
            && event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }

    private func moveLogo() {
        let letters: CGFloat = switch model.currentLayout?.language {
        case "en": -1
        case "ru": 1
        default: 0
        }
        motion.move(to: Logo.Pose(letters: letters, closed: model.activeRule == nil ? 0 : 1))
        showLogo()
    }

    private func showLogo() {
        window.show(Logo.menuBarImage(motion.pose), label: model.activeRule.map { "Oops: keeps the layout in \($0.name)" } ?? "Oops")
    }
}
