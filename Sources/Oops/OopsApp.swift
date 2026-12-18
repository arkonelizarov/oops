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
        // Auto-launch may have been changed in System Settings meanwhile.
        window.onOpen = { [model] in model.readAutoLaunch() }
        window.onClose = { [model] in
            model.closeList()
            model.message = nil
        }
        // Both tell about a change just before it happens.
        model.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] in self?.moveLogo() }.store(in: &watching)
        motion.$pose.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.showLogo() }.store(in: &watching)
        model.start(mayRestart: { [window] in window.mayRestart })
        moveLogo()
        showLogo()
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
