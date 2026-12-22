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

    /// Saves what the person chose. Turned on from a disk image, it is not saved: the login item may lead to the image, so the first
    /// start from Applications has to make a new one.
    public static func remember(_ on: Bool, in settings: some SettingsStore, isReadOnly: Bool) {
        if on, isReadOnly { settings.removeObject(forKey: "autoLaunch") } else { settings.set(on, forKey: "autoLaunch") }
        settings.removeObject(forKey: Move.unknownLogin)
    }

    /// Returns what to tell the user when macOS refuses, or nil.
    public static func set(_ on: Bool, _ item: some LoginItem, app: String) -> String? {
        var hasFailed = false
        do {
            // Also before turning it on: a login item that is there already may lead to a disk image that was ejected.
            if item.state == .on { try item.turnOff() }
            if on { try item.turnOn() }
        } catch {
            hasFailed = true
        }
        // macOS reports an error in this case too, but what to do about it helps more.
        if on, item.state == .needsApproval { return "Allow \(app) in System Settings → General → Login Items." }
        return hasFailed || (item.state == .on) != on ? "Could not change Auto-launch." : nil
    }
}
