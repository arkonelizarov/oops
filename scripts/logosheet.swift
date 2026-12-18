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
        let states: [(String, Logo.Pose)] = [("No rule", .init(letters: -1)), ("Closing", .init(letters: -1, closed: 0.5)),
                                              ("English", .init(letters: -1, closed: 1)), ("Rolling", .init(letters: 0.6, closed: 1)),
                                              ("Russian", .init(letters: 1, closed: 1)), ("Other", .init())]
        for (index, (name, pose)) in states.enumerated() {
            let x = 360 + CGFloat(index) * 105
            Logo.draw(pose, in: CGRect(x: x, y: 225, width: 90, height: 90), color: .black)
            Logo.draw(pose, in: CGRect(x: x + 10, y: 130, width: 70, height: 70), color: .black, small: true)
            Logo.draw(pose, in: CGRect(x: x + 36, y: 95, width: 18, height: 18), color: .black, small: true)
            let text = NSAttributedString(string: name, attributes: [.font: NSFont.systemFont(ofSize: 15), .foregroundColor: NSColor.gray])
            text.draw(at: NSPoint(x: x + 45 - text.size().width / 2, y: 60))
        }
        try bitmap.representation(using: .png, properties: [:])!.write(to: URL(filePath: CommandLine.arguments[1]))
    }
}
