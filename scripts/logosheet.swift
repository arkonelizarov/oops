// Usage: logo OUTPUT.png. Draws the icon, and the menu bar logo in its states at real size (2x) and enlarged.
import AppKit

@main struct LogoSheet {
    static func main() throws {
        let size = NSSize(width: 1000, height: 360)
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 2000, pixelsHigh: 720, bitsPerSample: 8, samplesPerPixel: 4,
                                      hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        bitmap.size = size
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSColor.white.set()
        NSRect(origin: .zero, size: size).fill()
        Logo.drawAppIcon(in: CGRect(x: 10, y: 20, width: 320, height: 320))
        let states: [(String, Logo.Pose)] = [("No rule", .init()), ("Opening", .init(gaze: -0.5, awake: 0.5)),
                                              ("English", .init(gaze: -1, awake: 1)), ("Russian", .init(gaze: 1, awake: 1))]
        for (index, (name, pose)) in states.enumerated() {
            let x = 360 + CGFloat(index) * 155
            Logo.draw(pose, in: CGRect(x: x, y: 170, width: 126, height: 112), color: .black)
            Logo.draw(pose, in: CGRect(x: x + 53, y: 105, width: 20, height: 17), color: .black)
            let text = NSAttributedString(string: name, attributes: [.font: NSFont.systemFont(ofSize: 15), .foregroundColor: NSColor.gray])
            text.draw(at: NSPoint(x: x + 63 - text.size().width / 2, y: 60))
        }
        try bitmap.representation(using: .png, properties: [:])!.write(to: URL(filePath: CommandLine.arguments[1]))
    }
}
