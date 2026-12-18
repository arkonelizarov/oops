// Usage: sheet FOLDER OUTPUT.png COLUMNS [names]. Puts SVG tiles on one sheet, each also at menu bar size.
import AppKit
let folder = URL(filePath: CommandLine.arguments[1]), columns = Int(CommandLine.arguments[3])!, named = CommandLine.arguments.contains("names")
let tiles = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasSuffix("-tile.svg") }.sorted()
let rows = (tiles.count + columns - 1) / columns, w = 210.0, h = 240.0
let size = NSSize(width: w * Double(columns) + 20, height: h * Double(rows) + 10)
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * 2, pixelsHigh: Int(size.height) * 2, bitsPerSample: 8, samplesPerPixel: 4,
                              hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
bitmap.size = size
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
NSColor.white.set(); NSRect(origin: .zero, size: size).fill()
for (i, file) in tiles.enumerated() {
    let x = 20 + Double(i % columns) * w, y = size.height - Double(i / columns + 1) * h
    NSImage(contentsOf: folder.appending(path: file))!.draw(in: NSRect(x: x, y: y + 35, width: 190, height: 190))
    NSImage(contentsOf: folder.appending(path: file.replacingOccurrences(of: "-tile", with: "-bar")))!.draw(in: NSRect(x: x + 168, y: y + 8, width: 20, height: 20))
    let parts = file.split(separator: "-")
    let label = named ? "\(i + 1)  \(parts[1])" : "\(i + 1)"
    NSAttributedString(string: label, attributes: [.font: NSFont.systemFont(ofSize: 15, weight: .semibold)]).draw(at: NSPoint(x: x + 4, y: y + 9))
}
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(filePath: CommandLine.arguments[2]))
