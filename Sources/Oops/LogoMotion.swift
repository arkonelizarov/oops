import AppKit

/// Moves the menu bar logo towards its new pose like a soft spring. It only runs while something moves.
@MainActor final class LogoMotion: ObservableObject {
    @Published private(set) var pose = Logo.Pose()
    private var target = Logo.Pose()
    private var speed = Logo.Pose()
    private var timer: Timer?
    private var last = 0.0

    func move(to target: Logo.Pose) {
        self.target = target
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            stop()
        } else if timer == nil, pose != target {
            last = CACurrentMediaTime()
            let timer = Timer(timeInterval: 1 / 60, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.step(to: CACurrentMediaTime()) }
            }
            // Keeps moving while a menu is open.
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        }
    }

    private func step(to now: Double) {
        let elapsed = min(now - last, 0.05)
        last = now
        var next = pose
        (next.letters, speed.letters) = Self.spring(pose.letters, speed.letters, target.letters, elapsed: elapsed)
        (next.closed, speed.closed) = Self.spring(pose.closed, speed.closed, target.closed, elapsed: elapsed)
        pose = next
        if abs(target.letters - pose.letters) < 0.004, abs(target.closed - pose.closed) < 0.004,
           abs(speed.letters) < 0.04, abs(speed.closed) < 0.04 { stop() }
    }

    private func stop() {
        timer?.invalidate()
        timer = nil
        speed = Logo.Pose()
        pose = target
    }

    /// A critically damped spring: no overshoot, and a change of direction halfway stays smooth.
    nonisolated static func spring(_ position: CGFloat, _ speed: CGFloat, _ target: CGFloat, elapsed: Double) -> (CGFloat, CGFloat) {
        let stiffness: CGFloat = 14
        let distance = position - target
        let push = speed + stiffness * distance
        let decay = exp(-stiffness * elapsed)
        return (target + (distance + push * elapsed) * decay, (speed - stiffness * push * elapsed) * decay)
    }
}
