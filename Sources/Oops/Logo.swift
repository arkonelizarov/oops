import AppKit

/// The Oops logo: a padlock with the current layout on it. It is closed while a rule holds the layout and open otherwise.
/// Shared by the app icon and the menu bar.
enum Logo {
    /// Everything in between is drawn too, so the logo can move smoothly.
    struct Pose: Equatable {
        /// -1 shows EN, 1 shows RU, 0 shows no letters. The letters roll from one to the other.
        var letters: CGFloat = 0
        /// 0 is open, 1 is closed.
        var closed: CGFloat = 0
    }

    /// Measures of the drawing, y grows downwards and the body starts at 0.
    private struct Shape {
        let body: CGSize, corner: CGFloat
        let shackle: CGFloat, opening: CGFloat, rise: CGFloat
        let letters: CGFloat, letterCentre: CGFloat

        static let large = Shape(body: CGSize(width: 76, height: 49), corner: 13, shackle: 29, opening: 16, rise: 35,
                                 letters: 29, letterCentre: 24.5)
        /// For the menu bar and the smallest icons: the same lock with letters as large as they can be.
        static let small = Shape(body: CGSize(width: 88, height: 56), corner: 15, shackle: 29, opening: 16, rise: 32,
                                 letters: 39, letterCentre: 28)
    }

    /// Fits the lock into `rect`, centred, in the current context. The letters are see-through.
    static func draw(_ pose: Pose, in rect: CGRect, color: NSColor, small: Bool = false) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let shape = small ? Shape.small : .large
        let height = shape.body.height + shape.rise
        let scale = min(rect.width / shape.body.width, rect.height / height)
        context.saveGState()
        context.translateBy(x: rect.midX, y: rect.midY + (height / 2 - shape.rise) * scale)
        context.scaleBy(x: scale, y: -scale)
        // A layer, so that cutting out the letters does not cut through what is behind the logo.
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        defer {
            context.endTransparencyLayer()
            context.restoreGState()
        }
        let closed = min(max(pose.closed, 0), 1), roll = min(max(pose.letters, -1), 1)
        let body = CGRect(x: -shape.body.width / 2, y: 0, width: shape.body.width, height: shape.body.height)

        context.setStrokeColor(color.cgColor)
        context.setFillColor(color.cgColor)
        let radius = (shape.shackle + shape.opening) / 2, width = shape.shackle - shape.opening
        context.setLineWidth(width)
        context.move(to: CGPoint(x: -radius, y: 4))
        context.addArc(center: CGPoint(x: 0, y: shape.shackle - shape.rise), radius: radius, startAngle: .pi, endAngle: 0, clockwise: false)
        context.addLine(to: CGPoint(x: radius, y: 4))
        context.strokePath()
        // An open lock has its right leg out of the body.
        let open = 1 - closed
        context.clear(CGRect(x: 2, y: -11 * open, width: shape.shackle, height: 15 * open))
        context.addPath(CGPath(roundedRect: body, cornerWidth: shape.corner, cornerHeight: shape.corner, transform: nil))
        context.fillPath()

        context.clip(to: body)
        context.setBlendMode(.clear)
        for (word, place) in [(english, -1.0), (russian, 1.0)] where abs(roll - place) < 1 {
            context.saveGState()
            context.translateBy(x: 0, y: shape.letterCentre + (place - roll) * shape.body.height)
            context.scaleBy(x: shape.letters, y: shape.letters)
            context.addPath(word)
            context.fillPath(using: .evenOdd)
            context.restoreGState()
        }
    }

    /// The words are one unit high and centred on zero.
    private static var english: CGPath {
        let path = CGMutablePath()
        // E, then N.
        path.addLines(between: [(-0.805, -0.5), (-0.185, -0.5), (-0.185, -0.245), (-0.525, -0.245), (-0.525, -0.1275), (-0.228, -0.1275),
                                (-0.228, 0.1275), (-0.525, 0.1275), (-0.525, 0.245), (-0.185, 0.245), (-0.185, 0.5), (-0.805, 0.5)]
            .map { CGPoint(x: $0.0, y: $0.1) })
        path.closeSubpath()
        path.addLines(between: [(-0.015, -0.5), (0.253, -0.5), (0.537, 0.08), (0.537, -0.5), (0.805, -0.5), (0.805, 0.5),
                                (0.537, 0.5), (0.253, -0.08), (0.253, 0.5), (-0.015, 0.5)]
            .map { CGPoint(x: $0.0, y: $0.1) })
        path.closeSubpath()
        return path
    }

    private static var russian: CGPath {
        let path = CGMutablePath()
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        // R with its hole.
        path.move(to: point(-0.84, -0.5))
        path.addLine(to: point(-0.42, -0.5))
        path.addArc(center: point(-0.42, -0.175), radius: 0.325, startAngle: -.pi / 2, endAngle: .pi * 0.34, clockwise: false)
        for corner in [point(-0.03, 0.5), point(-0.335, 0.5), point(-0.5, 0.15), point(-0.565, 0.15), point(-0.565, 0.5), point(-0.84, 0.5)] {
            path.addLine(to: corner)
        }
        path.closeSubpath()
        path.move(to: point(-0.565, -0.26))
        path.addLine(to: point(-0.43, -0.26))
        path.addArc(center: point(-0.43, -0.175), radius: 0.085, startAngle: -.pi / 2, endAngle: .pi / 2, clockwise: false)
        path.addLine(to: point(-0.565, -0.09))
        path.closeSubpath()
        // U.
        path.move(to: point(0.08, -0.5))
        path.addLine(to: point(0.35, -0.5))
        path.addLine(to: point(0.35, 0.13))
        path.addArc(center: point(0.46, 0.13), radius: 0.11, startAngle: .pi, endAngle: 0, clockwise: true)
        path.addLine(to: point(0.57, -0.5))
        path.addLine(to: point(0.84, -0.5))
        path.addLine(to: point(0.84, 0.13))
        path.addArc(center: point(0.46, 0.13), radius: 0.38, startAngle: 0, endAngle: .pi, clockwise: false)
        path.closeSubpath()
        return path
    }

    /// A template image, so macOS tints it for light and dark menu bars.
    /// The lock is 16 points high with a point of space around it, the size of the system icons next to it.
    static func menuBarImage(_ pose: Pose) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { bounds in
            draw(pose, in: bounds.insetBy(dx: 1, dy: 1), color: .black, small: true)
            return true
        }
        image.isTemplate = true
        return image
    }

    /// App icon on Apple's 1024 grid (824 pt body).
    static func drawAppIcon(in bounds: CGRect) {
        let unit = bounds.width / 1024
        let body = bounds.insetBy(dx: 100 * unit, dy: 100 * unit)
        // One flat colour with a black logo, like superdone.co.
        NSColor(srgbRed: 208 / 255, green: 1, blue: 0, alpha: 1).set()
        NSBezierPath(roundedRect: body, xRadius: 185 * unit, yRadius: 185 * unit).fill()
        draw(Pose(letters: -1, closed: 1), in: body.insetBy(dx: 66 * unit, dy: 66 * unit), color: .black, small: bounds.width <= 32)
    }
}
