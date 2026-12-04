import SwiftUI

/// Close action injected by FloatingCover so content can run the exit animation instead of the
/// system dismiss.
private struct FloatingCloseKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    var floatingClose: (() -> Void)? {
        get { self[FloatingCloseKey.self] }
        set { self[FloatingCloseKey.self] = newValue }
    }
}

extension View {
    /// Telegram-style floating card: a transparent full-screen cover with a dim layer, spring
    /// in/out and swipe-down to close. The content lays out the card itself (insets, corners).
    func floatingCover<Item: Identifiable, Content: View>(
        item: Binding<Item?>, @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        modifier(FloatingCoverModifier(item: item, content: content))
    }
}

private struct FloatingCoverModifier<Item: Identifiable, CoverContent: View>: ViewModifier {
    @Binding var item: Item?
    let content: (Item) -> CoverContent
    @State private var shown: Item?

    func body(content base: Content) -> some View {
        base
            .onChange(of: item?.id) { _, _ in
                // Present/dismiss without the system slide; FloatingCoverHost animates the card.
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { shown = item }
            }
            .fullScreenCover(item: $shown) { value in
                FloatingCoverHost(onDismissed: {
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) {
                        shown = nil
                        item = nil
                    }
                }) {
                    content(value)
                }
                .presentationBackground(.clear)
            }
    }
}

private struct FloatingCoverHost<Content: View>: View {
    let onDismissed: () -> Void
    @ViewBuilder let content: Content
    @State private var visible = false
    @State private var drag: CGFloat = 0
    @State private var closing = false

    var body: some View {
        GeometryReader { geo in
            let travel = geo.size.height + geo.safeAreaInsets.bottom + 40
            ZStack {
                Color.black
                    .opacity(visible ? 0.5 * (1 - min(drag / 500, 0.8)) : 0)
                    .ignoresSafeArea()
                    .onTapGesture { close() }
                content
                    .offset(y: visible ? max(drag, 0) : travel)
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 14)
                            .onChanged { value in
                                guard !closing else { return }
                                drag = max(value.translation.height, 0)
                            }
                            .onEnded { value in
                                guard !closing else { return }
                                if value.translation.height > 120 || value.predictedEndTranslation.height > 320 {
                                    close()
                                } else {
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { drag = 0 }
                                }
                            }
                    )
                    .environment(\.floatingClose, close)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { visible = true }
        }
    }

    private func close() {
        guard !closing else { return }
        closing = true
        withAnimation(.spring(response: 0.32, dampingFraction: 0.95)) {
            visible = false
            drag = 0
        } completion: {
            onDismissed()
        }
    }
}
