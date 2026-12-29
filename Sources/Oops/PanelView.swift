import OopsCore
import SwiftUI

enum FooterItem { case add, claude, launch, update, quit }

struct PanelView: View {
    @ObservedObject var model: AppModel
    /// The footer icon under the pointer.
    @State var hovered: FooterItem?
    /// An icon just clicked, whose tip stays away until the pointer leaves it.
    @State private var quiet: FooterItem?
    /// The app under the pointer.
    @State var hoveredRule: Rule.ID?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let choices = model.choices { AppPicker(model: model, apps: choices) } else { main }
        }
        .padding(14)
        .frame(width: 290)
        // Opaque, so the desktop does not show through (also in screenshots).
        .background(Color(nsColor: .windowBackgroundColor).ignoresSafeArea())
        // Once for every message that appears, when the window is there.
        .task(id: model.message) { await announce(model.message) }
    }

    /// VoiceOver says a new message by itself.
    private func announce(_ message: String?) async {
        guard let message else { return }
        // VoiceOver first tells about the window that has just opened.
        try? await Task.sleep(for: .seconds(0.3))
        guard !Task.isCancelled else { return }
        var text = AttributedString(message)
        text.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(text).post()
    }

    @ViewBuilder private var main: some View {
        // A message takes the place of the header, so the window does not jump.
        header
            .opacity(model.message == nil ? 1 : 0)
            .accessibilityHidden(model.message != nil)
            .overlay(alignment: .leading) { if let message = model.message { note(message).lineLimit(2) } }
        if model.layouts.isEmpty {
            note("Turn on a Russian or English layout in System Settings → Keyboard → Input Sources.")
        } else if model.rules.isEmpty {
            Text("Click + to lock a language to an app.").font(.callout).foregroundStyle(.secondary)
        }
        if model.rules.count > 8 { ScrollView { rows }.frame(height: 300) } else if !model.rules.isEmpty { rows }
        if model.offersClaudeHelp { ConnectStrip(model: model) }
        footer
    }

    /// The app in front and the layout it has now.
    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(model.front?.name ?? "Oops").font(.headline).lineLimit(1)
            Spacer(minLength: 8)
            if let layout = model.currentLayout {
                HStack(spacing: 4) {
                    if model.activeRule != nil { Image(systemName: "lock.fill").imageScale(.small).accessibilityLabel("Always") }
                    Text(Locale(identifier: "en").localizedString(forLanguageCode: layout.language) ?? layout.name)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize()
            }
        }
    }

    private var rows: some View {
        VStack(spacing: 2) {
            ForEach(model.rules) { rule in
                RuleRow(model: model, rule: rule, isHovered: hoveredRule == rule.id)
                    .onHover { hoveredRule = $0 ? rule.id : (hoveredRule == rule.id ? nil : hoveredRule) }
            }
        }
        .padding(.horizontal, -8)
    }

    private func note(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "info.circle.fill").foregroundStyle(.secondary).accessibilityHidden(true)
            Text(text).font(.caption).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var version: String { Build.current?.description ?? "" }

    private var footer: some View {
        HStack(spacing: 14) {
            SymbolButton(symbol: "plus") { model.openList() }
                .foregroundStyle(.primary)
                .disabled(model.layouts.isEmpty)
                .onHover { hover(.add, $0) }
                .accessibilityLabel("Add an app")
            Spacer().overlay(alignment: hovered == .add ? .leading : .trailing) { tip }
            // 16 points between the icons: each has 5 more on every side to click.
            HStack(spacing: 6) {
                button(.claude, model.claudeAccess ? .claudeOn : .claudeOff, isOn: model.claudeAccess) {
                    // Its tip would cover the strip that appears: it stays away until the pointer leaves and comes back.
                    quiet = .claude
                    hovered = nil
                    model.setClaudeAccess(!model.claudeAccess)
                }
                    .accessibilityLabel("Claude access")
                    .accessibilityValue(model.claudeAccess ? "On" : "Off")
                    .accessibilityHint(model.claudeAccess ? "Turn off Claude access." : "Turn on Claude access. \(ConnectHint.whatClaudeGets)")
                button(.launch, model.autoLaunch ? .launchOn : .launchOff, isOn: model.autoLaunch) { model.setAutoLaunch(!model.autoLaunch) }
                    .accessibilityLabel("Auto-launch")
                    .accessibilityValue(model.autoLaunch ? "On" : "Off")
                button(.update, model.autoUpdate ? .updateOn : .updateOff, isOn: model.autoUpdate) { model.autoUpdate.toggle() }
                    .accessibilityLabel("Auto-update")
                    .accessibilityValue(model.autoUpdate ? "On" : "Off")
                    .accessibilityHint([model.updateNote, "Version \(version)"].compactMap { $0 }.joined(separator: ". "))
                button(.quit, .quit) { NSApp.terminate(nil) }
                    .accessibilityLabel("Quit Oops")
            }
            // The space to click around the icons takes no room in the window.
            .padding(.horizontal, -5)
            .padding(.vertical, -6.5)
        }
        .font(.system(size: 13, weight: .medium))
        .onDisappear { hovered = nil }
    }

    private func button(_ item: FooterItem, _ icon: FooterIcon, isOn: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            icon.image.frame(width: 28, height: 28).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(isOn ? Color.accentColor : .primary.opacity(hovered == item ? 1 : 0.68))
        .onHover { hover(item, $0) }
    }

    /// Shown at once, unlike the system tooltip, which waits. It uses the free space next to the icons, so it covers nothing.
    @ViewBuilder private var tip: some View {
        if let tipText {
            Text(tipText)
                .font(.caption)
                // A long one takes up to four lines.
                .lineLimit(4)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.primary.opacity(0.12)))
                .shadow(color: .black.opacity(0.18), radius: 4, y: 1)
                // Wider than the space between the icons, so fewer lines are needed: it may cover the plus meanwhile.
                // One line sits on the icons; more lines go upwards, never past the bottom of the window.
                .frame(width: 145, height: 24, alignment: hovered == .add ? .bottomLeading : .bottomTrailing)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private var tipText: String? {
        switch hovered {
        case .add: "Add an app"
        case .claude: model.claudeAccess ? "Claude access on" : "Turn on Claude access. \(ConnectHint.whatClaudeGets)"
        case .launch: "Auto-launch \(model.autoLaunch ? "on" : "off")"
        case .update where model.autoUpdate && model.updateNote != nil: model.updateNote
        case .update: "Auto-update \(model.autoUpdate ? "on" : "off"), \(version)"
        case .quit: "Quit"
        case nil: nil
        }
    }

    private func hover(_ icon: FooterItem, _ inside: Bool) {
        if !inside, quiet == icon { quiet = nil }
        if inside, quiet != icon { hovered = icon } else if hovered == icon { hovered = nil }
    }
}

/// A symbol that can be clicked in a square of 28 points but takes only its own place in the window.
private struct SymbolButton: View {
    let symbol: String
    /// How far the square goes to the right of the symbol. Without it, the symbol is in the middle.
    var right: CGFloat?
    let action: () -> Void

    var body: some View {
        Image(systemName: symbol).hidden().overlay(alignment: right == nil ? .center : .trailing) {
            Button(action: action) {
                Image(systemName: symbol)
                    .padding(.trailing, right ?? 0)
                    .frame(width: 28, height: 28, alignment: right == nil ? .center : .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .fixedSize()
            .offset(x: right ?? 0)
        }
    }
}

/// One app and its layout. The cross, the Delete key and a right-click delete it.
private struct RuleRow: View {
    @ObservedObject var model: AppModel
    let rule: Rule
    let isHovered: Bool
    /// The keyboard is on the app or on something in its row.
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(nsImage: AppList.icon(rule.app)).resizable().frame(width: 24, height: 24).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(rule.name).lineLimit(1)
                if !isInstalled { Text("Its layout is turned off").font(.caption).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 8)
            // Its place is always kept, so nothing moves when it appears.
            SymbolButton(symbol: "xmark") { model.remove(rule) }
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
                .accessibilityLabel("Delete \(rule.name)")
                .opacity(isHovered || isFocused ? 1 : 0)
            picker.labelsHidden().controlSize(.small).fixedSize()
                .accessibilityAction(named: "Delete") { model.remove(rule) }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(model.activeRule == rule ? Color.primary.opacity(0.06) : .clear, in: RoundedRectangle(cornerRadius: 8))
        .contentShape(Rectangle())
        .contextMenu { Button("Delete", role: .destructive) { model.remove(rule) } }
        .contentShape(.focusEffect, RoundedRectangle(cornerRadius: 8))
        .focusable()
        .onDeleteCommand { model.remove(rule) }
        .focused($isFocused)
    }

    /// EN | RU, or a menu with full names when a language has several layouts.
    @ViewBuilder private var picker: some View {
        let layout = Binding(get: { rule.layout }, set: { model.set($0, for: rule) })
        if Layout.haveShortNames(model.layouts) {
            Picker("Layout for \(rule.name)", selection: layout) {
                ForEach(model.layouts) { Text($0.language.uppercased()).tag($0.id) }
            }
            .pickerStyle(.segmented)
        } else {
            Picker("Layout for \(rule.name)", selection: layout) {
                ForEach(model.layouts) { Text($0.name).tag($0.id) }
            }
            .frame(maxWidth: 130)
        }
    }

    private var isInstalled: Bool { model.layouts.contains { $0.id == rule.layout } }
}

/// Every installed app, with a search. The arrow keys choose, Return adds, Escape goes back.
private struct AppPicker: View {
    @ObservedObject var model: AppModel
    let apps: [AppInfo]
    @State private var text = ""
    @State private var hovered: String?
    /// Chosen with the arrow keys; otherwise Return takes the first one.
    @State private var chosen: String?

    private var found: [AppInfo] { Search.filter(apps, text) { $0.name } }
    private var next: AppInfo? { found.first { $0.id == chosen } ?? found.first }

    private func move(_ step: Int, _ scroll: ScrollViewProxy) {
        let found = found
        guard !found.isEmpty else { return }
        let index = found.firstIndex { $0.id == chosen } ?? (text.isEmpty ? -1 : 0)
        chosen = found[min(max(index + step, 0), found.count - 1)].id
        hovered = nil
        scroll.scrollTo(chosen)
    }

    var body: some View {
        ScrollViewReader { scroll in VStack(alignment: .leading, spacing: 12) { content(scroll) } }
    }

    @ViewBuilder private func content(_ scroll: ScrollViewProxy) -> some View {
        HStack(spacing: 8) {
            SymbolButton(symbol: "chevron.left", right: 8) { model.closeList() }
                .font(.system(size: 13, weight: .medium))
                .accessibilityLabel("Back")
            SearchField(text: $text, move: { move($0, scroll) }, submit: { if let next { model.add(next) } }, cancel: { model.closeList() })
                .onChange(of: text) { chosen = nil }
        }
        ScrollView {
            LazyVStack(spacing: 0) {
                // The search looks through all apps at once, without headings.
                let parts = text.isEmpty ? Recommended.split(found) { $0.id } : (recommended: [], others: found)
                if !parts.recommended.isEmpty {
                    heading("Recommended")
                    rows(parts.recommended)
                    if !parts.others.isEmpty { heading("All apps").padding(.top, 8) }
                }
                rows(parts.others)
            }
        }
        .frame(height: 300)
        .padding(.horizontal, -8)
        .overlay { if found.isEmpty, !apps.isEmpty { Text("No such app").font(.callout).foregroundStyle(.secondary) } }
        Button("Not in the list? Choose a file…") { model.chooseApp() }
            .buttonStyle(.borderless)
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.bottom, 4)
            .accessibilityAddTraits(.isHeader)
    }

    private func rows(_ apps: [AppInfo]) -> some View {
        ForEach(apps) { app in
            Button { model.add(app) } label: { row(app) }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isNext(app) ? .isSelected : [])
                .onHover { hovered = $0 ? app.id : (hovered == app.id ? nil : hovered) }
        }
    }

    /// What Return adds is marked once the search or the arrow keys are used.
    private func isNext(_ app: AppInfo) -> Bool { (chosen != nil || !text.isEmpty) && app == next }

    private func row(_ app: AppInfo) -> some View {
        let isMarked = hovered == app.id || (hovered == nil && isNext(app))
        return HStack(spacing: 8) {
            Image(nsImage: AppList.icon(app.id, path: app.path)).resizable().frame(width: 20, height: 20).accessibilityHidden(true)
            Text(app.name).lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(isMarked ? Color.primary.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 6))
        .contentShape(Rectangle())
    }
}

/// "Now connect Claude." above the icons, with the button to the help. A line of its own, so it covers nothing; the window
/// grows by its height. Seen until Show How is pressed or Claude access is turned off. Oops cannot know whether Claude is
/// connected, so it never says so.
struct ConnectStrip: View {
    @ObservedObject var model: AppModel

    var body: some View {
        HStack(spacing: 8) {
            Text(ConnectHint.title).font(.callout).lineLimit(1)
            Spacer(minLength: 0)
            Button(ConnectHint.button) { model.openClaudeHelp() }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .accessibilityHint("Opens the instructions on superdone.co")
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        .background { RoundedRectangle(cornerRadius: 9).fill(Color.accentColor.opacity(0.10)) }
        .accessibilityElement(children: .contain)
    }
}
