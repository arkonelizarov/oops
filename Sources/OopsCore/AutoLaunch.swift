/// Opening the app at login, as macOS sees it.
public protocol LoginItem {
    var state: LoginItemState { get }
    func turnOn() throws
    func turnOff() throws
}

public enum LoginItemState: Sendable {
    case on, off
    /// Turned off in System Settings. Only the user can turn it on again, and only there.
    case needsApproval
}

public enum AutoLaunch {
    /// Only at the first start, and once more under the new name. After that the user decides, here or in System Settings.
    /// A start from a disk image does not count: at login the image would be gone.
    public static func turnsOnAtStart(_ settings: some SettingsStore, after move: Move.Result, isReadOnly: Bool) -> Bool {
        !isReadOnly && settings.object(forKey: "autoLaunch") == nil && move != .failed
    }

    /// Returns what to tell the user when macOS refuses, or nil.
    public static func set(_ on: Bool, _ item: some LoginItem, app: String) -> String? {
        var hasFailed = false
        do {
            if on, item.state != .on { try item.turnOn() }
            if !on, item.state == .on { try item.turnOff() }
        } catch {
            hasFailed = true
        }
        // macOS reports an error in this case too, but what to do about it helps more.
        if on, item.state == .needsApproval { return "Allow \(app) in System Settings → General → Login Items." }
        return hasFailed || (item.state == .on) != on ? "Could not change Auto-launch." : nil
    }
}
