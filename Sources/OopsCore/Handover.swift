/// Takes the login item away before a copy with another bundle identifier takes over. For macOS that copy is another
/// app, so it cannot do this itself. It reads `autoLaunch` and adds its own.
public enum Handover {
    /// Set before the login item is removed, so it comes back if the app is never replaced.
    static let mark = "leftLogin"

    public static func leave(_ item: some LoginItem, _ settings: SettingsStore) {
        let wasOn = item.state == .on
        settings.set(wasOn, forKey: "autoLaunch")
        settings.set(wasOn, forKey: mark)
        // Also one that was turned off in System Settings: it would stay in the list there. A failure does not stop
        // the update, and the item itself writes it to the log.
        if item.state != .off { try? item.turnOff() }
    }

    /// The login item is gone only because of the handover, not because the user turned it off.
    public static func isUnderWay(_ settings: SettingsStore) -> Bool { settings.object(forKey: mark) as? Bool == true }

    /// The app was not replaced after all. Returns what to tell the user, or nil.
    public static func takeBack(_ item: some LoginItem, _ settings: SettingsStore, app: String) -> String? {
        defer { settings.removeObject(forKey: mark) }
        return isUnderWay(settings) ? AutoLaunch.set(true, item, app: app) : nil
    }
}
