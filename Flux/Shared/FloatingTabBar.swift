import SwiftUI

/// Bottom row: floating glass capsule with the tabs, plus the round glass "new chat" button on the
/// Chats tab. The selected tab sits on its own highlighted pill that slides between items.
struct TabBarRow: View {
    let tab: AppTab
    let unread: Int
    let showCompose: Bool
    var onSelect: (AppTab) -> Void
    var composeItems: () -> [GlassMenuItem]

    @EnvironmentObject private var settings: AppSettings
    @Environment(\.palette) private var p
    @Namespace private var pillNS

    var body: some View {
        GlassGroup(spacing: 12) {
            HStack(spacing: 12) {
                HStack(spacing: 0) {
                    ForEach(AppTab.allCases) { item in
                        tabButton(item)
                    }
                }
                .padding(5)
                .frame(height: 64)
                .fluxGlass(Capsule(), fallbackTint: p.glassFill)
                .shadow(color: .black.opacity(p.isLight ? 0.10 : 0.30), radius: 16, y: 6)

                GlassMenuButton(accessibilityLabel: settings.t("new_message"), items: composeItems) {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 21, weight: .medium))
                        .foregroundStyle(p.text)
                        .frame(width: 64, height: 64)
                        .fluxGlass(Circle(), interactive: true, fallbackTint: p.glassFill)
                        .contentShape(Circle())
                        .shadow(color: .black.opacity(p.isLight ? 0.10 : 0.30), radius: 16, y: 6)
                }
                .frame(width: showCompose ? 64 : 0)
                .opacity(showCompose ? 1 : 0)
                .scaleEffect(showCompose ? 1 : 0.4)
                .allowsHitTesting(showCompose)
            }
        }
        .animation(.spring(response: 0.38, dampingFraction: 0.82), value: showCompose)
        .animation(.spring(response: 0.38, dampingFraction: 0.8), value: tab)
    }

    private func tabButton(_ item: AppTab) -> some View {
        let active = item == tab
        return Button { onSelect(item) } label: {
            VStack(spacing: 3) {
                Image(systemName: item.icon)
                    .font(.system(size: 20, weight: .semibold))
                    .frame(height: 24)
                    .overlay(alignment: .topTrailing) {
                        if item == .chats && unread > 0 {
                            Text(unread > 99 ? "99+" : "\(unread)")
                                .font(.roboto(11, .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5)
                                .frame(minWidth: 18, minHeight: 18)
                                .background(p.danger, in: Capsule())
                                .overlay(Capsule().stroke(p.isLight ? Color.white : p.bg, lineWidth: 1.5))
                                .offset(x: 14, y: -6)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                Text(settings.t(item.titleKey))
                    .font(.roboto(11, .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(active ? p.accent : p.text.opacity(0.75))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                if active {
                    Capsule()
                        .fill(p.accent.opacity(p.isLight ? 0.13 : 0.2))
                        .matchedGeometryEffect(id: "pill", in: pillNS)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(settings.t(item.titleKey))
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}
