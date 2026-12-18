import Foundation

/// Where settings are kept. In the app it is `UserDefaults`, in the tests something made up.
public protocol SettingsStore: AnyObject {
    func object(forKey key: String) -> Any?
    func set(_ value: Any?, forKey key: String)
    func removeObject(forKey key: String)
}

extension UserDefaults: SettingsStore {}

/// Brings the settings along after the app got another bundle identifier.
public enum Move {
    static let mark = "hasMovedSettings"

    /// Returns whether settings were moved just now. The old ones are removed only after every new one was read back, so
    /// a failure loses nothing and the next start tries again.
    public static func settings(_ keys: [String], from old: SettingsStore, to new: SettingsStore) -> Bool {
        guard new.object(forKey: mark) == nil else { return false }
        let found = keys.filter { old.object(forKey: $0) != nil }
        for key in found { new.set(old.object(forKey: key), forKey: key) }
        guard found.allSatisfy({ (old.object(forKey: $0) as? NSObject) == (new.object(forKey: $0) as? NSObject) }) else { return false }
        new.set(true, forKey: mark)
        for key in found { old.removeObject(forKey: key) }
        return !found.isEmpty
    }
}
