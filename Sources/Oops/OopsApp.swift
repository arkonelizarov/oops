import Combine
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
        quitOldCopy()
        // Only now: the model reads and moves the settings when it is made.
        NSApplication.shared.delegate = shared
        NSApplication.shared.setActivationPolicy(.accessory)
        NSApplication.shared.run()
    }

    /// For macOS a copy with the old bundle identifier is another app, so both could run and argue about the layout.
    private static func quitOldCopy() {
        let old = NSRunningApplication.runningApplications(withBundleIdentifier: AppModel.oldBundleID)
        old.forEach { $0.terminate() }
        let deadline = Date(timeIntervalSinceNow: 3)
        while old.contains(where: { !$0.isTerminated }), Date() < deadline { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05)) }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = .shortcuts(app: "Oops", closing: window)
        window.onEscape = { [model] in
            defer { model.closeList() }
            return model.choices != nil
        }
        // Auto-launch may have been changed in System Settings meanwhile.
        window.onOpen = { [model] in model.readAutoLaunch() }
        window.onClose = { [model] in
            model.closeList()
            model.clearMessage()
        }
        // Both tell about a change just before it happens.
        model.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] in self?.moveLogo() }.store(in: &watching)
        motion.$pose.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.showLogo() }.store(in: &watching)
        let isQuiet = startedQuietly
        model.start(mayRestart: { [window] in window.mayRestart })
        moveLogo()
        showLogo()
        // The menu bar places the icon a moment after launch, and the window hangs under it.
        if !isQuiet { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [window] in window.open() } }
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
