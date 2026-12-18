import OopsCore
import SwiftUI

enum FooterIcon { case launch, update, quit }

struct PanelView: View {
    @ObservedObject var model: AppModel
    /// The footer icon under the pointer.
    @State var hovered: FooterIcon?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if let message = model.message { note(message) }
            if model.layouts.isEmpty {
                note("Turn on a Russian or English layout in System Settings → Keyboard → Input Sources.")
            } else if model.rules.isEmpty {
                Text("Click + to give an app its own layout.").font(.callout).foregroundStyle(.secondary)
            }
            if model.rules.count > 8 { ScrollView { rows }.frame(height: 300) } else if !model.rules.isEmpty { rows }
            footer
        }
        .padding(14)
        .frame(width: 290)
        // Opaque, so the desktop does not show through (also in screenshots).
        .background(Color(nsColor: .windowBackgroundColor).ignoresSafeArea())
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
            ForEach(model.rules) { RuleRow(model: model, rule: $0) }
        }
        .padding(.horizontal, -8)
    }

    private func note(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "info.circle.fill").foregroundStyle(.secondary).accessibilityHidden(true)
            Text(text).font(.caption).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }

    private var footer: some View {
        HStack(spacing: 14) {
            Menu {
                ForEach(model.suggestions) { app in Button(app.name) { model.add(app) } }
                Divider()
                Button("Choose App…") { model.chooseApp() }
            } label: {
                Image(systemName: "plus")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .disabled(model.layouts.isEmpty)
            .help("Add an app")
            .accessibilityLabel("Add an app")
            Spacer().overlay(alignment: .trailing) { tip }
            IconToggle(isOn: $model.autoLaunch, icon: "play.circle", name: "Auto-launch")
                .onHover { hover(.launch, $0) }
            if model.canUpdate {
                IconToggle(isOn: $model.autoUpdate, icon: "checkmark.icloud", name: "Auto-update")
                    .accessibilityHint("Version \(version)")
                    .onHover { hover(.update, $0) }
            }
            Button { NSApp.terminate(nil) } label: { Image(systemName: "power") }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .onHover { hover(.quit, $0) }
                .accessibilityLabel("Quit Oops")
        }
        .font(.system(size: 13, weight: .medium))
        .onDisappear { hovered = nil }
    }

    /// Shown at once, unlike the system tooltip, which waits. It uses the free space next to the icons, so it covers nothing.
    @ViewBuilder private var tip: some View {
        if let tipText {
            Text(tipText)
                .font(.caption)
                .fixedSize()
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.primary.opacity(0.12)))
                .shadow(color: .black.opacity(0.18), radius: 4, y: 1)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private var tipText: String? {
        switch hovered {
        case .launch: "Auto-launch \(model.autoLaunch ? "on" : "off")"
        case .update where model.autoUpdate && model.updateNote != nil: model.updateNote
        case .update: "Auto-update \(model.autoUpdate ? "on" : "off") · \(version)"
        case .quit: "Quit"
        case nil: nil
        }
    }

    private func hover(_ icon: FooterIcon, _ inside: Bool) {
        if inside { hovered = icon } else if hovered == icon { hovered = nil }
    }
}

/// A small icon that is tinted when on.
private struct IconToggle: View {
    @Binding var isOn: Bool
    let icon: String
    let name: String

    var body: some View {
        Button { isOn.toggle() } label: { Image(systemName: icon) }
            .buttonStyle(.borderless)
            .foregroundStyle(isOn ? Color.accentColor : .secondary.opacity(0.6))
            .accessibilityLabel(name)
            .accessibilityValue(isOn ? "On" : "Off")
    }
}

/// One app and its layout. Right-click deletes it.
private struct RuleRow: View {
    @ObservedObject var model: AppModel
    let rule: Rule

    var body: some View {
        HStack(spacing: 8) {
            Image(nsImage: icon).resizable().frame(width: 24, height: 24).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(rule.name).lineLimit(1)
                if !isInstalled { Text("Its layout is turned off").font(.caption).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 8)
            picker.labelsHidden().controlSize(.small).fixedSize()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(model.activeRule == rule ? Color.primary.opacity(0.06) : .clear, in: RoundedRectangle(cornerRadius: 8))
        .contentShape(Rectangle())
        .contextMenu { Button("Delete", role: .destructive) { model.remove(rule) } }
        .accessibilityAction(named: "Delete") { model.remove(rule) }
    }

    /// EN | RU, or a menu with full names when a language has several layouts.
    @ViewBuilder private var picker: some View {
        let layout = Binding(get: { rule.layout }, set: { model.set($0, for: rule) })
        if Layout.haveShortNames(model.layouts) {
            Picker("Layout for \(rule.name)", selection: layout) {
                ForEach(model.layouts) { Text($0.language.uppercased()).help($0.name).tag($0.id) }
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

    private var icon: NSImage {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: rule.app) else {
            return NSWorkspace.shared.icon(for: .application)
        }
        return NSWorkspace.shared.icon(forFile: url.path)
    }
}
