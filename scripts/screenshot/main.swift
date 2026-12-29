// Usage: screenshot OUTPUT.png [empty] [off] [list] [tip] [tip-add] [tip-move] [tip-claude] [delete] [message] [damaged] [claude] [connect] [dark] [4x]. Draws the panel
// with a soft shadow. The window that holds it is never shown and nothing takes the focus. Built and run by scripts/screenshot.sh.
import AppKit
import SwiftUI

/// How many pixels to a point. Twice, as on a Retina screen; four times with "4x", for pictures looked at closely.
nonisolated(unsafe) let scale: CGFloat = CommandLine.arguments.contains("4x") ? 4 : 2

/// Never ordered in, so it never appears, not even off screen, yet the view in it draws at the scale above.
final class Unshown: NSWindow {
    override var backingScaleFactor: CGFloat { scale }
}

MainActor.assumeIsolated {
    _ = NSApplication.shared
    // No icon in the Dock, and nothing takes the focus.
    NSApp.setActivationPolicy(.prohibited)
    let dark = CommandLine.arguments.contains("dark")
    NSApp.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    AppModel.isPicking = CommandLine.arguments.contains("list")
    AppModel.isOff = CommandLine.arguments.contains("off")
    AppModel.isEmpty = CommandLine.arguments.contains("empty")
    let hovered: FooterItem? = CommandLine.arguments.contains("tip") ? .launch : CommandLine.arguments.contains("tip-add") ? .add : CommandLine.arguments.contains("tip-move") ? .update : CommandLine.arguments.contains("tip-claude") ? .claude : nil
    let view = NSHostingView(rootView: PanelView(model: AppModel(), hovered: hovered, hoveredRule: CommandLine.arguments.contains("delete") ? "dev.warp.Warp-Stable" : nil).environment(\.controlActiveState, .key).environment(\.displayScale, scale))
    view.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    view.frame = NSRect(origin: .zero, size: view.fittingSize)
    let window = Unshown(contentRect: view.frame, styleMask: .borderless, backing: .buffered, defer: true)
    window.contentView = view
    view.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.5))
    let size = view.bounds.size
    func bitmap(_ s: NSSize) -> NSBitmapImageRep {
        let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(s.width * scale), pixelsHigh: Int(s.height * scale), bitsPerSample: 8,
                                 samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        r.size = s
        return r
    }
    let shot = bitmap(size)
    view.cacheDisplay(in: view.bounds, to: shot)
    let margin = 60.0
    let out = bitmap(NSSize(width: size.width + 2 * margin, height: size.height + 2 * margin))
    let context = NSGraphicsContext(bitmapImageRep: out)!
    NSGraphicsContext.current = context
    let rect = NSRect(x: margin, y: margin, width: size.width, height: size.height)
    let shape = NSBezierPath(roundedRect: rect, xRadius: 12, yRadius: 12)
    context.cgContext.saveGState()
    context.cgContext.setShadow(offset: CGSize(width: 0, height: -16), blur: 40, color: NSColor.black.withAlphaComponent(0.35).cgColor)
    // The colour of this appearance, not of the Mac's own.
    view.appearance?.performAsCurrentDrawingAppearance { NSColor.windowBackgroundColor.set() }
    shape.fill()
    context.cgContext.restoreGState()
    context.cgContext.saveGState()
    shape.addClip()
    shot.draw(in: rect)
    context.cgContext.restoreGState()
    NSColor.black.withAlphaComponent(0.15).set()
    shape.lineWidth = 0.5
    shape.stroke()
    try! out.representation(using: .png, properties: [:])!.write(to: URL(filePath: CommandLine.arguments[1]))
}
