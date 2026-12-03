import SwiftUI

/// fx-toast from styles.css: bottom 18, radius 14, translucent slate, 160ms in / 180ms out.
@MainActor
final class ToastCenter: ObservableObject {
    enum Style: Equatable { case info, success, error }

    struct Item: Identifiable, Equatable {
        let id = UUID()
        let text: String
        let style: Style
    }

    @Published var current: Item?
    private var hideTask: Task<Void, Never>?

    func show(_ text: String, _ style: Style = .info) {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
            current = Item(text: text, style: style)
        }
        switch style {
        case .error: Haptics.error()
        case .success: Haptics.success()
        case .info: break
        }
        hideTask?.cancel()
        hideTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.18)) { self?.current = nil }
        }
    }
}

struct ToastHost: ViewModifier {
    @ObservedObject var center: ToastCenter

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let item = center.current {
                ToastView(item: item)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 18)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .id(item.id)
                    .onTapGesture { withAnimation(.easeOut(duration: 0.18)) { center.current = nil } }
            }
        }
    }
}

private struct ToastView: View {
    let item: ToastCenter.Item

    private var borderColor: Color {
        switch item.style {
        case .info: return Color(hex: 0x94A3B8, opacity: 0.22)
        case .success: return Color(hex: 0x22C55E, opacity: 0.45)
        case .error: return Color(hex: 0xEF4444, opacity: 0.5)
        }
    }

    var body: some View {
        Text(item.text)
            .font(.roboto(14, relativeTo: .subheadline))
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .lineSpacing(1)
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .frame(maxWidth: 560)
            .background(
                RoundedRectangle(cornerRadius: Tokens.Radius.toast, style: .continuous)
                    .fill(Color(hex: 0x0F172A, opacity: 0.92))
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: Tokens.Radius.toast, style: .continuous))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Tokens.Radius.toast, style: .continuous)
                    .stroke(borderColor, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.35), radius: 15, y: 12)
            .accessibilityAddTraits(.isStaticText)
    }
}
