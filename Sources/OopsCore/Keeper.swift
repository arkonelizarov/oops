import Foundation

/// Decides which keyboard layout should be on. It only thinks: the app tells it what happened, and it answers what to do.
///
/// - An app with a rule always has its layout. A switch by hand inside it is undone at once.
/// - Apps without a rule share one "free" layout, the last one used in any of them. It comes back when you return to them.
public struct Keeper {
    /// What the Mac looks like right now.
    public struct Situation {
        public var now: TimeInterval
        /// The layout that is on.
        public var current: String?
        /// Every layout and input method that can be selected, with those that can type passwords.
        public var installed: Set<String>
        public var latin: Set<String>
        /// A password field has the keyboard. macOS then allows only Latin layouts.
        public var isSecure: Bool
        /// Raycast, Spotlight or the like is open on top of the app that is in front.
        public var isPanelOpen: Bool
        /// The system setting "Automatically switch to a document's input source" is on.
        public var systemRemembers: Bool

        public init(now: TimeInterval, current: String?, installed: Set<String>, latin: Set<String>,
                    isSecure: Bool = false, isPanelOpen: Bool = false, systemRemembers: Bool = false) {
            self.now = now
            self.current = current
            self.installed = installed
            self.latin = latin
            self.isSecure = isSecure
            self.isPanelOpen = isPanelOpen
            self.systemRemembers = systemRemembers
        }
    }

    public enum Action: Equatable {
        case nothing
        case select(String)
        /// Not now. Ask again with `check` in a moment.
        case wait
    }

    /// Layout by bundle ID.
    public var rules: [String: String]
    public private(set) var front: String?
    /// The layout of the apps without a rule.
    public private(set) var free: String?

    /// Set while the free layout is on its way back. Until then, a change is not the user's.
    private var restoreUntil: TimeInterval?
    private var corrections: [TimeInterval] = []
    /// A rule was in force when we last looked. The layout it needs may be gone since.
    private var wasRuled = false

    /// How long a late change from the previous app may still arrive.
    public static let settling: TimeInterval = 0.6
    /// If something else keeps changing the layout, do not fight it more often than this every second.
    static let maxCorrections = 5

    /// `free` is the one from the last run, so a restart inside an app with a rule does not lose it.
    public init(rules: [String: String] = [:], free: String? = nil) {
        self.rules = rules
        self.free = free
    }

    /// The layout the app in front must have.
    public func wanted(_ installed: Set<String>) -> String? {
        front.flatMap { rules[$0] }.flatMap { installed.contains($0) ? $0 : nil }
    }

    /// Another app came to the front.
    public mutating func activated(_ app: String?, _ s: Situation) -> Action {
        front = app
        corrections = []
        return settle(s)
    }

    /// The user changed a rule, or layouts were added or removed.
    public mutating func rulesChanged(_ rules: [String: String], _ s: Situation) -> Action {
        self.rules = rules
        return settle(s)
    }

    private mutating func settle(_ s: Situation) -> Action {
        let isRuled = wanted(s.installed) != nil
        defer { wasRuled = isRuled }
        if isRuled {
            // Nothing was remembered yet: the layout before the first rule is the free one.
            if free == nil, !s.isSecure { free = s.current }
            restoreUntil = nil
        } else if wasRuled {
            // With the system setting on, macOS brings back each document's layout by itself.
            restoreUntil = s.systemRemembers ? nil : s.now + Self.settling
        } else if restoreUntil == nil {
            remember(s)
        }
        return check(s)
    }

    /// The layout changed: by hand, by macOS, by another app, or by us.
    public mutating func layoutChanged(_ s: Situation) -> Action {
        if wanted(s.installed) == nil {
            // The layout of the rule was just removed, and macOS chose another one.
            if wasRuled { return settle(s) }
            if restoreUntil == nil { remember(s) }
        }
        return check(s)
    }

    /// Makes sure the right layout is on.
    public mutating func check(_ s: Situation) -> Action {
        if let wanted = wanted(s.installed) {
            if s.current == wanted { return .nothing }
            // Typing in Raycast is not typing in the app behind it.
            if s.isPanelOpen || !canSelect(wanted, s) { return .wait }
            corrections.removeAll { s.now - $0 >= 1 }
            guard corrections.count < Self.maxCorrections else { return .wait }
            corrections.append(s.now)
            return .select(wanted)
        }
        guard let until = restoreUntil else {
            if free == nil { remember(s) }
            return .nothing
        }
        guard let free, s.installed.contains(free) else {
            restoreUntil = nil
            remember(s)
            return .nothing
        }
        if !canSelect(free, s) {
            // The password field may take a while. Put the layout back after it.
            restoreUntil = s.now + Self.settling
            return .wait
        }
        if s.now >= until {
            restoreUntil = nil
            remember(s)
            return .nothing
        }
        return s.current == free ? .wait : .select(free)
    }

    private mutating func remember(_ s: Situation) {
        // In a password field macOS picks the layout, not the user.
        if !s.isSecure, let current = s.current { free = current }
    }

    private func canSelect(_ layout: String, _ s: Situation) -> Bool { !s.isSecure || s.latin.contains(layout) }
}
