/// What the window has to tell once about the settings. It stays marked there until the person has seen it.
public enum Notice {
    public static let damagedRules = "Your list of apps could not be read. Please add them again."
    public static let unknownLogin = "Turn on Auto-launch to keep your layouts after a restart."

    /// The lost list matters more. The other one then waits for the next start.
    public static func waiting(in settings: SettingsStore) -> String? {
        func isMarked(_ key: String) -> Bool { settings.object(forKey: key) as? Bool == true }
        return isMarked(Rule.damaged) ? damagedRules : isMarked(Move.unknownLogin) ? unknownLogin : nil
    }

    /// Only the notice that was really shown counts as seen, not whatever else the window said.
    public static func seen(_ message: String?, in settings: SettingsStore) {
        switch message {
        case damagedRules: settings.removeObject(forKey: Rule.damaged)
        case unknownLogin: settings.removeObject(forKey: Move.unknownLogin)
        default: break
        }
    }
}
