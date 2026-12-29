import Foundation

/// A keyboard layout that is turned on in System Settings.
public struct Layout: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    /// "en", "ru"
    public let language: String

    public init(id: String, name: String, language: String) {
        self.id = id
        self.name = name
        self.language = language
    }

    /// The languages Oops offers for now.
    public static let languages = ["en", "ru"]

    /// English first, then Russian; the system's order within each.
    public static func choices(_ all: [Layout]) -> [Layout] {
        languages.flatMap { language in all.filter { $0.language == language } }
    }

    /// "EN" and "RU" are enough unless one language has several layouts.
    public static func haveShortNames(_ layouts: [Layout]) -> Bool {
        Set(layouts.map(\.language)).count == layouts.count
    }
}

/// One app and the layout it always has.
public struct Rule: Codable, Identifiable, Equatable, Sendable {
    public let app: String
    public let name: String
    public var layout: String
    public var id: String { app }

    public init(app: String, name: String, layout: String) {
        self.app = app
        self.name = name
        self.layout = layout
    }

    /// Set when damaged rules were put aside, until the user has been told.
    public static let damaged = "damagedRulesUntold"

    /// The saved rules. Damaged ones are put aside, where nothing overwrites them, and count as none.
    public static func load(from settings: SettingsStore) -> [Rule] {
        guard let saved = settings.object(forKey: "rules") else { return [] }
        if let data = saved as? Data, let rules = try? JSONDecoder().decode([Rule].self, from: data) { return rules }
        var number = 1
        while settings.object(forKey: "damagedRules\(number)") != nil { number += 1 }
        settings.set(saved, forKey: "damagedRules\(number)")
        settings.set(true, forKey: damaged)
        settings.removeObject(forKey: "rules")
        return []
    }

    /// The saved rules, read without changing anything. Nil when they cannot be read.
    public static func peek(from settings: SettingsStore) -> [Rule]? {
        guard let saved = settings.object(forKey: "rules") else { return [] }
        return (saved as? Data).flatMap { try? JSONDecoder().decode([Rule].self, from: $0) }
    }

    /// The rules as the keeper needs them. With duplicates, the last one counts.
    public static func table(_ rules: [Rule]) -> [String: String] {
        Dictionary(rules.map { ($0.app, $0.layout) }) { $1 }
    }
}

public struct OopsError: LocalizedError {
    public let errorDescription: String?
    public init(_ text: String) { errorDescription = text }
}
