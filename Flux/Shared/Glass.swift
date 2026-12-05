import SwiftUI

// Liquid Glass: real `glassEffect` when built with the iOS 26 SDK (Xcode 26) and running on iOS 26+,
// a translucent material with a hairline highlight everywhere else.

#if compiler(>=6.2)
@available(iOS 26.0, *)
private func fluxGlassStyle(tint: Color?, interactive: Bool) -> Glass {
    var glass = Glass.regular
    if let tint { glass = glass.tint(tint) }
    if interactive { glass = glass.interactive() }
    return glass
}
#endif

/// Fallback for iOS 17-25 (or older SDKs): ultra-thin material, optional tint layer, light rim.
struct MaterialGlass<S: Shape>: ViewModifier {
    let shape: S
    let tint: Color?
    @Environment(\.palette) private var p

    func body(content: Content) -> some View {
        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    if let tint { shape.fill(tint) }
                }
            }
            .overlay(shape.stroke(p.glassRim, lineWidth: 0.75))
    }
}

extension View {
    /// `tint` colors the iOS 26 glass; `fallbackTint` (or `tint`) is layered over the material on older systems.
    @ViewBuilder
    func fluxGlass<S: Shape>(_ shape: S, tint: Color? = nil, interactive: Bool = false,
                             fallbackTint: Color? = nil) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.glassEffect(fluxGlassStyle(tint: tint, interactive: interactive), in: shape)
        } else {
            self.modifier(MaterialGlass(shape: shape, tint: fallbackTint ?? tint))
        }
        #else
        self.modifier(MaterialGlass(shape: shape, tint: fallbackTint ?? tint))
        #endif
    }
}

/// GlassEffectContainer on iOS 26 so neighbouring glass shapes blend; a plain container elsewhere.
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 10
    @ViewBuilder var content: Content

    var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

/// Round glass glyph (used as a Menu label or inside GlassCircleButton).
struct GlassCircleLabel: View {
    let systemName: String
    var size: CGFloat = 36
    var foreground: Color? = nil
    @Environment(\.palette) private var p

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(foreground ?? p.text)
            .frame(width: size, height: size)
            .fluxGlass(Circle(), interactive: true, fallbackTint: p.glassFill)
            .contentShape(Circle())
    }
}

struct GlassCircleButton: View {
    let systemName: String
    var size: CGFloat = 36
    var foreground: Color? = nil
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            GlassCircleLabel(systemName: systemName, size: size, foreground: foreground)
        }
        .buttonStyle(PressableStyle())
    }
}

/// Telegram gift-card action: glyph on top, caption below, glass tile.
struct GlassActionButton: View {
    let icon: String
    let title: String
    var foreground: Color? = nil
    @Environment(\.palette) private var p
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 19, weight: .semibold))
                    .frame(height: 22)
                Text(title)
                    .font(.roboto(12, .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(foreground ?? p.text)
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .fluxGlass(RoundedRectangle(cornerRadius: 16, style: .continuous), interactive: true,
                       fallbackTint: p.glassFill)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PressableStyle())
    }
}
