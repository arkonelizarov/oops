/// Apps that usually need only English: terminals and code editors. Those that are installed open the list of apps, in this order.
public enum Recommended {
    static let apps = [
        "com.apple.Terminal", "dev.warp.Warp-Stable", "com.googlecode.iterm2", "com.mitchellh.ghostty", "net.kovidgoyal.kitty",
        "org.alacritty", "com.github.wez.wezterm", "co.zeit.hyper", "org.tabby",
        "com.apple.dt.Xcode", "com.microsoft.VSCode", "com.todesktop.230313mzl4w4u92", "dev.zed.Zed", "com.exafunction.windsurf",
        "com.sublimetext.4", "com.sublimetext.3", "com.panic.Nova", "com.google.android.studio",
        "com.jetbrains.intellij", "com.jetbrains.intellij.ce", "com.jetbrains.pycharm", "com.jetbrains.pycharm.ce",
        "com.jetbrains.WebStorm", "com.jetbrains.PhpStorm", "com.jetbrains.goland", "com.jetbrains.CLion", "com.jetbrains.rider",
        "com.jetbrains.rubymine", "com.jetbrains.rustrover", "com.jetbrains.datagrip",
    ]

    /// The recommended items in the order above, and the others in their own order.
    public static func split<Item>(_ items: [Item], id: (Item) -> String) -> (recommended: [Item], others: [Item]) {
        let recommended = apps.compactMap { app in items.first { id($0) == app } }
        return (recommended, items.filter { !apps.contains(id($0)) })
    }

    /// The layout a new rule starts with: English for a recommended app, otherwise the one that is on now.
    public static func layout(for app: String, current: Layout?, from layouts: [Layout]) -> Layout? {
        let usual = current ?? layouts.first
        guard apps.contains(app), usual?.language != "en" else { return usual }
        return layouts.first { $0.language == "en" } ?? usual
    }
}
