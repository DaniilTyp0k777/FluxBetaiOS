import SwiftUI

/// .chat-header / .settings-panel-header: 56pt bar, surface background, hairline bottom border.
struct FluxHeader<Leading: View, Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    var onBack: (() -> Void)? = nil
    @ViewBuilder var leading: () -> Leading
    @ViewBuilder var trailing: () -> Trailing

    @Environment(\.palette) private var p

    /// Glass header: round back button, centred title capsule, trailing actions.
    var body: some View {
        GlassGroup(spacing: 8) {
            ZStack {
                VStack(spacing: 1) {
                    Text(title)
                        .font(.roboto(16, .bold, relativeTo: .headline))
                        .foregroundStyle(p.text)
                        .lineLimit(1)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.roboto(12, relativeTo: .caption))
                            .foregroundStyle(p.muted)
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 18)
                .frame(minHeight: 40)
                .fluxGlass(Capsule(), fallbackTint: p.glassFill)
                .padding(.horizontal, 64)

                HStack(spacing: 8) {
                    if let onBack {
                        HeaderIconButton(systemName: "chevron.left", label: "Back", action: onBack)
                            .foregroundStyle(p.text)
                    }
                    leading()
                    Spacer(minLength: 0)
                    trailing()
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .frame(minHeight: Tokens.Size.headerHeight)
        .background(p.bg.ignoresSafeArea(edges: .top))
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
    @Environment(\.palette) private var p

    var body: some View {
        Button(action: { Haptics.selection(); action() }) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 44, height: 44)
                .fluxGlass(Circle(), interactive: true, fallbackTint: p.glassFill)
                .contentShape(Circle())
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
