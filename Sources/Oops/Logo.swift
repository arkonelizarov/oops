import AppKit

/// The Oops logo: a key with a face. It looks left for English and right for Russian, dozes in apps without a rule,
/// and opens its eyes with an "oops" when a rule holds the layout. Shared by the app icon and the menu bar.
enum Logo {
    /// Where it looks, and how awake it is. Everything in between is drawn too, so the logo can move smoothly.
    struct Pose: Equatable {
        /// -1 is left (English), 1 is right (Russian).
        var gaze: CGFloat = 0
        /// 0 dozes, 1 is wide awake.
        var awake: CGFloat = 0
    }

    private static let grid = CGSize(width: 72, height: 64)

    /// Fits the key into `rect`, centred, in the current context. The gaps are see-through.
    static func draw(_ pose: Pose, in rect: CGRect, color: NSColor) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let scale = min(rect.width / grid.width, rect.height / grid.height)
        context.saveGState()
        context.translateBy(x: rect.midX - grid.width * scale / 2, y: rect.midY - grid.height * scale / 2)
        context.scaleBy(x: scale, y: scale)
        // A layer, so that cutting out the face does not cut through what is behind the logo.
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        defer {
            context.endTransparencyLayer()
            context.restoreGState()
        }
        let awake = min(max(pose.awake, 0), 1), gaze = min(max(pose.gaze, -1), 1)
        // The key goes down and up again on its way between the two states.
        let press = 3 * sin(.pi * awake)

        func fill(_ path: CGPath, _ mode: CGBlendMode) {
            context.setBlendMode(mode)
            context.setFillColor(color.cgColor)
            context.addPath(path)
            context.fillPath()
        }
        func oval(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> CGPath {
            CGPath(ellipseIn: CGRect(x: x - width / 2, y: y - height / 2, width: width, height: height), transform: nil)
        }
        func rounded(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
            CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        }

        // The base peeks out under the cap, with a gap between them.
        let cap = CGRect(x: 0, y: 11 - press, width: 72, height: 53)
        fill(rounded(CGRect(x: 0, y: 0, width: 72, height: 44), 17), .normal)
        fill(rounded(cap.insetBy(dx: -5, dy: -5), 22), .clear)
        fill(rounded(cap, 17), .normal)

        // Closed eyes are short lines; they grow into round ones with pupils.
        let eyeY = cap.minY + 31, look = 4.2 * gaze
        for side: CGFloat in [-1, 1] {
            let x = 36 + side * 14 + (1 - awake) * look
            let height = 5 + 18 * awake, width = 16 + 7 * awake
            fill(rounded(CGRect(x: x - width / 2, y: eyeY - height / 2, width: width, height: height), height / 2), .clear)
            if awake > 0.35 {
                let pupil = 11 * (awake - 0.35) / 0.65
                fill(oval(x + look, eyeY, pupil, pupil), .normal)
            }
        }
        // The "o" of "oops".
        let mouth = 4 + 5 * awake
        fill(oval(36 + look * 0.6, cap.minY + 11.5, mouth + 2 * (1 - awake), mouth), .clear)
    }

    /// A template image, so macOS tints it for light and dark menu bars.
    static func menuBarImage(_ pose: Pose) -> NSImage {
        let image = NSImage(size: NSSize(width: 20, height: 17), flipped: false) { bounds in
            draw(pose, in: bounds, color: .black)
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
        draw(Pose(gaze: -1, awake: 1), in: body.insetBy(dx: 155 * unit, dy: 155 * unit), color: .black)
    }
}
