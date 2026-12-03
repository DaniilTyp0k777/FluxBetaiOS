import SwiftUI

/// .settings-row-item: surface card, 1pt border, radius 14, 34pt icon tile.
struct SettingsRow<Accessory: View>: View {
    let icon: String
    let title: String
    var subtitle: String? = nil
    var iconTint: Color? = nil
    @ViewBuilder var accessory: () -> Accessory

    @Environment(\.palette) private var p

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(iconTint ?? p.accent)
                .frame(width: Tokens.Size.rowIcon, height: Tokens.Size.rowIcon)
                .background(p.bg, in: RoundedRectangle(cornerRadius: Tokens.Radius.tile, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.tile, style: .continuous).stroke(p.border, lineWidth: 1))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.roboto(14, .medium, relativeTo: .subheadline))
                    .foregroundStyle(p.text)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.roboto(12, relativeTo: .caption))
                        .foregroundStyle(p.muted)
                }
            }
            Spacer(minLength: 8)
            accessory()
        }
        .padding(12)
        .background(p.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous).stroke(p.border, lineWidth: 1))
        .contentShape(Rectangle())
    }
}

extension SettingsRow where Accessory == EmptyView {
    init(icon: String, title: String, subtitle: String? = nil, iconTint: Color? = nil) {
        self.init(icon: icon, title: title, subtitle: subtitle, iconTint: iconTint, accessory: { EmptyView() })
    }
}

struct Chevron: View {
    var value: String? = nil
    @Environment(\.palette) private var p
    var body: some View {
        HStack(spacing: 6) {
            if let value {
                Text(value).font(.roboto(12, relativeTo: .caption)).foregroundStyle(p.muted)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color(hex: 0x64748B))
        }
    }
}

struct SettingsToggleRow: View {
    let icon: String
    let title: String
    var subtitle: String? = nil
    @Binding var isOn: Bool
    @Environment(\.palette) private var p

    var body: some View {
        SettingsRow(icon: icon, title: title, subtitle: subtitle) {
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .tint(p.accent)
                .onChange(of: isOn) { _, _ in Haptics.selection() }
        }
    }
}

struct SectionLabel: View {
    let text: String
    @Environment(\.palette) private var p
    var body: some View {
        Text(text.uppercased())
            .font(.roboto(12, .medium, relativeTo: .caption))
            .foregroundStyle(p.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .padding(.top, 8)
    }
}

/// Text field styled like the web modal inputs on the themed surfaces.
struct ThemedField: View {
    let placeholder: String
    @Binding var text: String
    var axis: Axis = .horizontal
    @Environment(\.palette) private var p

    var body: some View {
        TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(p.muted), axis: axis)
            .font(.roboto(15, relativeTo: .body))
            .foregroundStyle(p.text)
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .background(p.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous).stroke(p.border, lineWidth: 1))
    }
}
