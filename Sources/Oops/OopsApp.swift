import SwiftUI

@main
struct OopsApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            PanelView(model: delegate.model)
        } label: {
            MenuBarLabel(model: delegate.model)
        }
        .menuBarExtraStyle(.window)
    }
}

private struct MenuBarLabel: View {
    @ObservedObject var model: AppModel
    @StateObject private var motion = LogoMotion()

    var body: some View {
        Image(nsImage: Logo.menuBarImage(motion.pose))
            .accessibilityLabel(model.activeRule.map { "Oops: keeps the layout in \($0.name)" } ?? "Oops")
            .onAppear { motion.move(to: target) }
            .onChange(of: target) { motion.move(to: $1) }
    }

    private var target: Logo.Pose {
        let letters: CGFloat = switch model.currentLayout?.language {
        case "en": -1
        case "ru": 1
        default: 0
        }
        return Logo.Pose(letters: letters, closed: model.activeRule == nil ? 0 : 1)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()

    func applicationDidFinishLaunching(_ notification: Notification) { model.start() }
}
