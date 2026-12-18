// Usage: logos OUTPUT.png. Ten logo ideas: the icon, and the same mark at menu bar size.
import AppKit

/// Black shapes on a 100 x 100 grid. "Cut" makes them see-through.
@MainActor struct Pen {
    let context: CGContext
    func path(_ p: CGPath, cut: Bool) {
        context.setBlendMode(cut ? .clear : .normal)
        context.setFillColor(.black)
        context.addPath(p)
        context.fillPath()
    }
    func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, cut: Bool = false) { oval(x, y, r, r, cut: cut) }
    func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, cut: Bool = false) {
        path(CGPath(ellipseIn: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry), transform: nil), cut: cut)
    }
    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, cut: Bool = false) {
        path(CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil), cut: cut)
    }
    /// A polygon with soft corners.
    func shape(_ points: [(CGFloat, CGFloat)], soft: CGFloat = 0, cut: Bool = false) {
        let p = CGMutablePath()
        p.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
        p.closeSubpath()
        path(p, cut: cut)
        if soft > 0 { line(p, soft, cut: cut) }
    }
    func line(_ p: CGPath, _ width: CGFloat, cut: Bool = false) {
        context.setBlendMode(cut ? .clear : .normal)
        context.setStrokeColor(.black)
        context.setLineWidth(width)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.addPath(p)
        context.strokePath()
    }
    func line(_ points: [(CGFloat, CGFloat)], _ width: CGFloat, cut: Bool = false) {
        let p = CGMutablePath()
        p.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
        line(p, width, cut: cut)
    }
    /// Two round eyes with pupils that look aside.
    func eyes(_ y: CGFloat, apart: CGFloat, _ r: CGFloat, pupil: CGFloat, look: CGFloat) {
        for side: CGFloat in [-1, 1] {
            dot(50 + side * apart, y, r, cut: true)
            dot(50 + side * apart + look, y, pupil)
        }
    }
}

@main @MainActor struct Logos {
    static let ideas: [(String, (Pen) -> Void)] = [
        ("Oo", { p in
            for x: CGFloat in [26, 74] {
                p.dot(x, 60, 26)
                p.dot(x, 60, 16.5, cut: true)
                p.dot(x - 6, 60, 8.5)
            }
            p.dot(50, 17, 12)
            p.dot(50, 17, 4.5, cut: true)
        }),
        ("Я + R", { p in
            for side: CGFloat in [-1, 1] {
                func x(_ v: CGFloat) -> CGFloat { 50 + side * v }
                p.line([(x(18), 44), (x(38), 11)], 16)
            }
            p.box(3, 40, 94, 56, 27)
            p.box(42, 3, 16, 60, 2)
            p.eyes(68, apart: 22, 14, pupil: 7, look: -5)
        }),
        ("Tongue", { p in
            p.box(6, 24, 88, 72, 25)
            p.dot(31, 70, 9, cut: true)
            p.dot(69, 70, 9, cut: true)
            p.box(24, 43, 52, 9, 4.5, cut: true)
            p.box(32, 3, 36, 46, 18, cut: true)
            p.box(38, 9, 24, 36, 12)
            p.line([(50, 28), (50, 40)], 4, cut: true)
        }),
        ("Two sides", { p in
            p.dot(50, 50, 47)
            p.context.saveGState()
            p.context.clip(to: CGRect(x: 50, y: 0, width: 50, height: 100))
            p.dot(50, 50, 39, cut: true)
            p.dot(69, 59, 9)
            p.dot(50, 31, 10)
            p.context.restoreGState()
            p.dot(31, 59, 9, cut: true)
            p.context.saveGState()
            p.context.clip(to: CGRect(x: 0, y: 0, width: 50, height: 100))
            p.dot(50, 31, 10, cut: true)
            p.context.restoreGState()
        }),
        ("Cat", { p in
            p.shape([(14, 50), (14, 90), (42, 70)], soft: 8)
            p.shape([(86, 50), (86, 90), (58, 70)], soft: 8)
            p.box(10, 8, 80, 70, 34)
            p.box(10, 42, 80, 30, 4)
            p.eyes(47, apart: 19, 13, pupil: 6.5, look: 4.5)
            p.dot(50, 24, 5.5, cut: true)
        }),
        ("Chameleon", { p in
            let tail = CGMutablePath()
            tail.move(to: CGPoint(x: 66, y: 52))
            tail.addCurve(to: CGPoint(x: 92, y: 30), control1: CGPoint(x: 86, y: 56), control2: CGPoint(x: 94, y: 44))
            tail.addCurve(to: CGPoint(x: 72, y: 24), control1: CGPoint(x: 90, y: 12), control2: CGPoint(x: 72, y: 10))
            tail.addCurve(to: CGPoint(x: 81, y: 30), control1: CGPoint(x: 72, y: 32), control2: CGPoint(x: 80, y: 35))
            p.line(tail, 8)
            p.line([(34, 40), (30, 14)], 9)
            p.line([(56, 40), (56, 14)], 9)
            p.oval(50, 50, 30, 20)
            p.shape([(10, 48), (44, 86), (46, 44)], soft: 14)
            p.dot(29, 58, 13, cut: true)
            p.dot(25, 58, 6.5)
            p.box(4, 2, 92, 8, 4)
        }),
        ("Owl", { p in
            p.shape([(12, 56), (12, 92), (44, 78)], soft: 8)
            p.shape([(88, 56), (88, 92), (56, 78)], soft: 8)
            p.box(8, 4, 84, 82, 38)
            p.box(8, 42, 84, 30, 4)
            p.eyes(57, apart: 19.5, 17.5, pupil: 9, look: -5)
            p.shape([(44, 36), (56, 36), (50, 25)], soft: 4, cut: true)
        }),
        ("Bubble", { p in
            p.shape([(22, 40), (20, 8), (54, 30)], soft: 6)
            p.box(4, 24, 92, 72, 33)
            p.eyes(65, apart: 18, 13, pupil: 6.5, look: 4.5)
            p.dot(50, 40, 6, cut: true)
        }),
        ("Globe", { p in
            p.dot(50, 50, 47)
            p.line(CGPath(ellipseIn: CGRect(x: 27, y: 3, width: 46, height: 94), transform: nil), 5, cut: true)
            p.line([(5, 78), (95, 78)], 5, cut: true)
            for x: CGFloat in [30, 70] {
                p.dot(x, 56, 20)
                p.dot(x, 56, 14, cut: true)
                p.dot(x - 4.5, 56, 7)
            }
            p.dot(50, 26, 11)
            p.dot(50, 26, 6, cut: true)
        }),
        ("Ghost", { p in
            p.box(10, 34, 80, 62, 40)
            p.box(10, 4, 80, 62, 0)
            for x: CGFloat in [10, 36.7, 63.3, 90] { p.shape([(x - 8, 1), (x + 8, 1), (x, 13)], soft: 5, cut: true) }
            p.oval(35, 62, 9, 13, cut: true)
            p.oval(65, 62, 9, 13, cut: true)
            p.oval(50, 37, 6, 7.5, cut: true)
        }),
    ]

    static func draw(_ idea: (Pen) -> Void, in rect: CGRect) {
        let context = NSGraphicsContext.current!.cgContext
        context.saveGState()
        context.translateBy(x: rect.minX, y: rect.minY)
        context.scaleBy(x: rect.width / 100, y: rect.height / 100)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        idea(Pen(context: context))
        context.endTransparencyLayer()
        context.restoreGState()
    }

    static func main() throws {
        let cell = NSSize(width: 220, height: 262), size = NSSize(width: cell.width * 5 + 20, height: cell.height * 2 + 20)
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * 2, pixelsHigh: Int(size.height) * 2, bitsPerSample: 8,
                                      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        bitmap.size = size
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSColor.white.set()
        NSRect(origin: .zero, size: size).fill()
        for (index, (name, idea)) in ideas.enumerated() {
            let x = 20 + CGFloat(index % 5) * cell.width, y = size.height - CGFloat(index / 5 + 1) * cell.height
            NSColor(srgbRed: 208 / 255, green: 1, blue: 0, alpha: 1).set()
            NSBezierPath(roundedRect: NSRect(x: x, y: y + 42, width: 200, height: 200), xRadius: 45, yRadius: 45).fill()
            draw(idea, in: CGRect(x: x + 40, y: y + 82, width: 120, height: 120))
            let text = NSAttributedString(string: "\(index + 1)  \(name)", attributes: [.font: NSFont.systemFont(ofSize: 16, weight: .semibold), .foregroundColor: NSColor.black])
            text.draw(at: NSPoint(x: x + 4, y: y + 13))
            draw(idea, in: CGRect(x: x + 176, y: y + 14, width: 18, height: 18))
        }
        try bitmap.representation(using: .png, properties: [:])!.write(to: URL(filePath: CommandLine.arguments[1]))
    }
}
