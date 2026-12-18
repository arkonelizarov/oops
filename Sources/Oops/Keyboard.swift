import AppKit
@preconcurrency import Carbon
import OopsCore

/// The Mac's keyboard layouts, through Apple's public Text Input Sources. Needs no permissions.
@MainActor
enum Keyboard {
    private struct Source {
        let source: TISInputSource
        let id: String

        init?(_ source: TISInputSource) {
            self.source = source
            guard let id = Self.value(source, kTISPropertyInputSourceID) as? String else { return nil }
            self.id = id
        }

        func text(_ key: CFString) -> String { Self.value(source, key) as? String ?? "" }
        func flag(_ key: CFString) -> Bool { Self.value(source, key) as? Bool ?? false }
        var language: String {
            let languages = Self.value(source, kTISPropertyInputSourceLanguages) as? [String]
            return languages?.first.map { String($0.prefix { $0 != "-" }) } ?? ""
        }

        private static func value(_ source: TISInputSource, _ key: CFString) -> Any? {
            TISGetInputSourceProperty(source, key).map { Unmanaged<AnyObject>.fromOpaque($0).takeUnretainedValue() }
        }
    }

    /// Everything that is turned on and can be typed with, input methods included.
    private static func sources() -> [Source] {
        let all = TISCreateInputSourceList(nil, false)?.takeRetainedValue() as? [TISInputSource] ?? []
        return all.compactMap(Source.init).filter {
            $0.text(kTISPropertyInputSourceCategory) == kTISCategoryKeyboardInputSource as String
                && $0.flag(kTISPropertyInputSourceIsSelectCapable)
        }
    }

    /// The Russian and English layouts that are turned on in System Settings.
    static func choices() -> [Layout] {
        Layout.choices(sources().filter { $0.text(kTISPropertyInputSourceType) == kTISTypeKeyboardLayout as String }.map {
            Layout(id: $0.id, name: $0.text(kTISPropertyLocalizedName), language: $0.language)
        })
    }

    static func select(_ id: String) {
        guard let match = sources().first(where: { $0.id == id }) else { return }
        let status = TISSelectInputSource(match.source)
        if status != noErr { NSLog("Oops could not select %@: %d", id, status) }
    }

    static func situation() -> Keeper.Situation {
        let sources = sources()
        return Keeper.Situation(
            now: ProcessInfo.processInfo.systemUptime,
            current: TISCopyCurrentKeyboardInputSource().flatMap { Source($0.takeRetainedValue())?.id },
            installed: Set(sources.map(\.id)),
            latin: Set(sources.filter { $0.flag(kTISPropertyInputSourceIsASCIICapable) }.map(\.id)),
            isSecure: IsSecureEventInputEnabled(),
            isPanelOpen: isPanelOpen(),
            systemRemembers: systemRemembers())
    }

    /// Apps that take the keyboard in a panel without coming to the front.
    private static let panelApps = panelOnlyApps.union(["com.1password.1password"])
    /// Those that have no ordinary window, so a rule for them could never work.
    static let panelOnlyApps: Set<String> = ["com.raycast.macos", "com.apple.Spotlight", "com.runningwithcrayons.Alfred"]

    /// Looks only at the owner, level and size of windows, which needs no Screen Recording permission.
    private static func isPanelOpen() -> Bool {
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return windows.contains { window in
            guard let layer = window[kCGWindowLayer as String] as? Int, layer > 0,
                  window[kCGWindowAlpha as String] as? Double ?? 1 > 0,
                  let bounds = window[kCGWindowBounds as String] as? [String: Double],
                  bounds["Width"] ?? 0 >= 300, bounds["Height"] ?? 0 >= 44,
                  let pid = window[kCGWindowOwnerPID as String] as? pid_t,
                  let app = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier else { return false }
            return panelApps.contains(app)
        }
    }

    /// System Settings → Keyboard → Input Sources → "Automatically switch to a document's input source".
    private static func systemRemembers() -> Bool {
        let domain = "com.apple.HIToolbox" as CFString
        CFPreferencesAppSynchronize(domain)
        let properties = CFPreferencesCopyAppValue("AppleGlobalTextInputProperties" as CFString, domain) as? [String: Any]
        return (properties?["TextInputGlobalPropertyPerContextInput"] as? NSNumber)?.boolValue ?? false
    }
}
