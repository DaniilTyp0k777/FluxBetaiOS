import SwiftUI

/// .chat-header / .settings-panel-header: 56pt bar, surface background, hairline bottom border.
struct FluxHeader<Leading: View, Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    var onBack: (() -> Void)? = nil
    @ViewBuilder var leading: () -> Leading
    @ViewBuilder var trailing: () -> Trailing

    @Environment(\.palette) private var p

    var body: some View {
        HStack(spacing: 10) {
            if let onBack {
                HeaderIconButton(systemName: "chevron.left", label: "Back", action: onBack)
                    .foregroundStyle(p.text)
            }
            leading()
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.roboto(16, .medium, relativeTo: .headline))
                    .foregroundStyle(p.text)
                    .lineLimit(1)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.roboto(12, relativeTo: .caption))
                        .foregroundStyle(p.muted)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing()
        }
        .padding(.leading, onBack == nil ? 18 : 6)
        .padding(.trailing, 8)
        .frame(minHeight: Tokens.Size.headerHeight)
        .background(p.surface)
        .overlay(alignment: .bottom) { Rectangle().fill(p.border).frame(height: 1) }
    }
}

extension FluxHeader where Leading == EmptyView, Trailing == EmptyView {
    init(title: String, subtitle: String? = nil, onBack: (() -> Void)? = nil) {
        self.init(title: title, subtitle: subtitle, onBack: onBack, leading: { EmptyView() }, trailing: { EmptyView() })
    }
}

extension FluxHeader where Leading == EmptyView {
    init(title: String, subtitle: String? = nil, onBack: (() -> Void)? = nil, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.init(title: title, subtitle: subtitle, onBack: onBack, leading: { EmptyView() }, trailing: trailing)
    }
}

/// .chat-header-action: 36pt drawn circle, 44pt hit area.
struct HeaderIconButton: View {
    let systemName: String
    let label: String
    var action: () -> Void

    var body: some View {
        Button(action: { Haptics.selection(); action() }) {
            Image(systemName: systemName)
                .font(.system(size: 19, weight: .regular))
                .frame(width: Tokens.Size.headerAction, height: Tokens.Size.headerAction)
                .fluxGlass(Circle(), interactive: true, fallbackTint: Color.clear)
                .contentShape(Rectangle().inset(by: -4))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
    }
}

/// Subtle press feedback shared by icon buttons.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Primary filled button (accent).
struct PrimaryButton: View {
    let title: String
    var busy: Bool = false
    var color: Color? = nil
    var action: () -> Void
    @Environment(\.palette) private var p

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(title).opacity(busy ? 0 : 1)
                if busy { ProgressView().tint(.white) }
            }
            .font(.roboto(16, .medium, relativeTo: .headline))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 46)
            .fluxGlass(RoundedRectangle(cornerRadius: Tokens.Radius.input, style: .continuous),
                           tint: color ?? p.accent, interactive: true)
        }
        .buttonStyle(PressableStyle())
        .disabled(busy)
    }
}
