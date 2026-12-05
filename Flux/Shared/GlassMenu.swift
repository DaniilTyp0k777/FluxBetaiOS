import SwiftUI
import UIKit

/// One row of a glass menu.
struct GlassMenuItem: Identifiable {
    let id = UUID()
    var title: String
    var systemImage: String
    var destructive: Bool = false
    var checked: Bool = false
    var action: () -> Void
}

/// Window used only for the glass menu, above the app (including sheets and floating covers).
final class GlassMenuWindow: UIWindow {}

/// Replaces SwiftUI `Menu`: the system menu left translucent tinted rectangles (its highlight
/// platter) next to the buttons. This menu is a plain SwiftUI panel in its own window: it grows
/// with a spring from the button that opened it and has no system highlight at all.
@MainActor
final class GlassMenuCenter: ObservableObject {
    static let shared = GlassMenuCenter()

    struct Request {
        let items: [GlassMenuItem]
        let anchor: CGRect
        let palette: Palette
        let token = UUID()
    }

    @Published private(set) var request: Request?
    @Published private(set) var visible = false
    private var window: GlassMenuWindow?
    private var host: UIHostingController<GlassMenuLayer>?

    func present(items: [GlassMenuItem], anchor: CGRect, palette: Palette) {
        guard !items.isEmpty, let scene = Self.activeScene else { return }
        if window == nil || window?.windowScene !== scene {
            let w = GlassMenuWindow(windowScene: scene)
            w.windowLevel = .alert + 1
            w.backgroundColor = .clear
            let h = UIHostingController(rootView: GlassMenuLayer(center: self))
            h.view.backgroundColor = .clear
            w.rootViewController = h
            window = w
            host = h
        }
        window?.overrideUserInterfaceStyle = palette.isLight ? .light : .dark
        visible = false
        request = Request(items: items, anchor: anchor, palette: palette)
        window?.isHidden = false
        DispatchQueue.main.async {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.74)) { self.visible = true }
        }
    }

    func dismiss(then action: (() -> Void)? = nil) {
        guard request != nil else { action?(); return }
        let token = request?.token
        withAnimation(.spring(response: 0.26, dampingFraction: 0.92)) { visible = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            if self.request?.token == token {
                self.request = nil
                self.window?.isHidden = true
            }
            action?()
        }
    }

    private static var activeScene: UIWindowScene? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    }
}

struct GlassMenuLayer: View {
    @ObservedObject var center: GlassMenuCenter

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                Color.black.opacity(center.visible ? 0.06 : 0)
                    .contentShape(Rectangle())
                    .onTapGesture { center.dismiss() }
                if let request = center.request {
                    GlassMenuPanel(request: request, visible: center.visible, bounds: geo.size) { item in
                        Haptics.selection()
                        center.dismiss(then: item.action)
                    }
                    .environment(\.palette, request.palette)
                }
            }
        }
        .ignoresSafeArea()
    }
}

private struct GlassMenuPanel: View {
    let request: GlassMenuCenter.Request
    let visible: Bool
    let bounds: CGSize
    var onPick: (GlassMenuItem) -> Void

    private static let rowHeight: CGFloat = 46
    private static let width: CGFloat = 236
    private static let radius: CGFloat = 22

    var body: some View {
        let p = request.palette
        let a = request.anchor
        let height = CGFloat(request.items.count) * Self.rowHeight + 12
        let opensUp = a.midY > bounds.height * 0.55
        let alignTrailing = a.midX > bounds.width / 2
        let rawX = alignTrailing ? a.maxX - Self.width : a.minX
        let x = min(max(rawX, 12), bounds.width - Self.width - 12)
        let rawY = opensUp ? a.minY - 8 - height : a.maxY + 8
        let y = min(max(rawY, 50), bounds.height - height - 20)
        let anchor = UnitPoint(x: alignTrailing ? 1 : 0, y: opensUp ? 1 : 0)
        let shape = RoundedRectangle(cornerRadius: Self.radius, style: .continuous)

        VStack(spacing: 0) {
            ForEach(Array(request.items.enumerated()), id: \.element.id) { index, item in
                Button { onPick(item) } label: {
                    HStack(spacing: 12) {
                        Text(item.title)
                            .font(.roboto(15, .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Spacer(minLength: 6)
                        if item.checked {
                            Image(systemName: "checkmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(p.accent)
                        }
                        Image(systemName: item.systemImage)
                            .font(.system(size: 16, weight: .medium))
                            .frame(width: 22)
                    }
                    .foregroundStyle(item.destructive ? p.danger : p.text)
                    .padding(.horizontal, 16)
                    .frame(height: Self.rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(MenuRowStyle())
                if index < request.items.count - 1 {
                    Rectangle().fill(p.text.opacity(0.08)).frame(height: 0.5).padding(.leading, 16)
                }
            }
        }
        .padding(.vertical, 6)
        .frame(width: Self.width)
        .fluxGlass(shape, tint: p.isLight ? Color.white.opacity(0.35) : p.bg.opacity(0.35),
                   fallbackTint: p.isLight ? Color.white.opacity(0.55) : p.surface.opacity(0.55))
        .clipShape(shape)
        .shadow(color: .black.opacity(p.isLight ? 0.14 : 0.35), radius: 24, y: 10)
        .scaleEffect(visible ? 1 : 0.2, anchor: anchor)
        .opacity(visible ? 1 : 0)
        .blur(radius: visible ? 0 : 6)
        .offset(x: x, y: y)
    }
}

private struct MenuRowStyle: ButtonStyle {
    @Environment(\.palette) private var p
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(p.text.opacity(configuration.isPressed ? 0.08 : 0))
    }
}

/// Button that opens a glass menu anchored to itself.
struct GlassMenuButton<Label: View>: View {
    var accessibilityLabel: String = ""
    var items: () -> [GlassMenuItem]
    @ViewBuilder var label: () -> Label

    @Environment(\.palette) private var p
    @State private var box = FrameBox()

    final class FrameBox { var rect: CGRect = .zero }

    var body: some View {
        Button {
            Haptics.light()
            GlassMenuCenter.shared.present(items: items(), anchor: box.rect, palette: p)
        } label: {
            label()
        }
        .buttonStyle(PressableStyle())
        .background {
            GeometryReader { g in
                let frame = g.frame(in: .global)
                Color.clear
                    .onAppear { box.rect = frame }
                    .onChange(of: frame) { _, f in box.rect = f }
            }
        }
        .accessibilityLabel(accessibilityLabel)
    }
}
