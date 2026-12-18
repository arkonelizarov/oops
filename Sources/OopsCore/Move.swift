import Foundation

/// Brings the settings along after the app got another bundle identifier.
public enum Move {
    public enum Result { case nothing, moved, failed }

    static let mark = "hasMovedSettings"
    /// Set when nobody can say whether Auto-launch was on, until the user has been told.
    public static let unknownLogin = "unknownAutoLaunch"

    /// The old settings are removed only after every new one was read back, so a failure loses nothing and the next
    /// start tries again.
    public static func settings(from old: SettingsStore, to new: SettingsStore) -> Result {
        guard new.object(forKey: mark) == nil else { return .nothing }
        var values: [String: Any] = [:]
        for key in ["rules", "free", "autoUpdate"] { values[key] = old.object(forKey: key) }
        let wasOn = old.object(forKey: "autoLaunch") as? Bool
        // 0.2.0 did not notice when it was turned off in System Settings. Later versions did, and only they saved the second key.
        let isExact = old.object(forKey: "updatesQuietly") as? Bool == true
        // If it was on for sure, nothing is saved, and the start adds the login item as after a first installation.
        if wasOn == false || (wasOn == true && !isExact) { values["autoLaunch"] = false }
        if wasOn == true, !isExact { values[unknownLogin] = true }

        for (key, value) in values { new.set(value, forKey: key) }
        guard values.allSatisfy({ ($0.value as? NSObject) == (new.object(forKey: $0.key) as? NSObject) }) else { return .failed }
        new.set(true, forKey: mark)
        for key in ["rules", "free", "autoUpdate", "autoLaunch", "updatesQuietly", "leftLogin"] { old.removeObject(forKey: key) }
        return values.isEmpty && wasOn == nil ? .nothing : .moved
    }
}
