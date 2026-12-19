import AppKit
import OopsCore

/// Two copies would argue about the layout and both update themselves.
@MainActor
enum OtherCopies {
    /// Ends every other copy, also one with the old bundle identifier: for macOS that is another app.
    /// Returns false if another copy stays and this one has to end.
    static func quit(id: String = Bundle.main.bundleIdentifier ?? "", oldID: String) -> Bool {
        // Makes macOS count this copy. Two that start in the same moment would otherwise both look before either can be seen.
        _ = NSApplication.shared
        let same = NSRunningApplication.runningApplications(withBundleIdentifier: id)
        guard let ending = Copies.ending(this: getpid(), others: same.map(\.processIdentifier).filter { $0 != getpid() }) else { return false }
        let others = same.filter { ending.contains($0.processIdentifier) }
        let all = others + NSRunningApplication.runningApplications(withBundleIdentifier: oldID)
        all.forEach { $0.terminate() }
        let deadline = Date(timeIntervalSinceNow: 3)
        while all.contains(where: { !$0.isTerminated }), Date() < deadline { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05)) }
        // A copy that asks for a file does not quit when asked. It has nothing to lose: every change is saved at once.
        others.filter { !$0.isTerminated }.forEach { $0.forceTerminate() }
        return true
    }
}
