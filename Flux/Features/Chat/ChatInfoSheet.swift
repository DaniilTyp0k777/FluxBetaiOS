import SwiftUI
import SwiftData

/// Chat details panel: profile, mute, gift, clear, delete.
struct ChatInfoSheet: View {
    let chat: Chat
    let me: Account
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var router: Router
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var p
    @State private var confirmDelete = false

    var body: some View {
        let peer = chat.kind == .direct ? chat.peerID.flatMap { session.account(id: $0) } : nil
        let service = ChatService(context: context)
        ScrollView {
            VStack(spacing: 14) {
                ChatAvatar(chat: chat, size: 96)
                    .padding(.top, 28)
                Text(chat.kind == .saved ? settings.t("saved_messages") : chat.title)
                    .font(.roboto(22, .medium, relativeTo: .title2))
                    .foregroundStyle(p.text)
                if let peer {
                    Text(peer.handle).font(.roboto(14)).foregroundStyle(p.accent)
                    if !peer.bio.isEmpty {
                        Text(peer.bio)
                            .font(.roboto(14))
                            .foregroundStyle(p.muted)
                            .multilineTextAlignment(.center)
                    }
                } else if !chat.about.isEmpty {
                    Text(chat.about).font(.roboto(14)).foregroundStyle(p.muted).multilineTextAlignment(.center)
                }

                VStack(spacing: 8) {
                    if chat.kind != .saved {
                        Button { service.toggleMute(chat) } label: {
                            SettingsRow(icon: chat.isMuted ? "speaker.slash" : "bell", title: settings.t("notifications")) {
                                Text(settings.t(chat.isMuted ? "off" : "on"))
                                    .font(.roboto(12)).foregroundStyle(p.muted)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    if let peer {
                        Button {
                            dismiss()
                            router.open(.giftShop(peer.id))
                        } label: {
                            SettingsRow(icon: "gift", title: settings.t("send_gift")) { Chevron() }
                        }
                        .buttonStyle(.plain)
                    }
                    Button { service.clearHistory(chat) } label: {
                        SettingsRow(icon: "eraser", title: settings.t("clear_history"), iconTint: p.danger)
                    }
                    .buttonStyle(.plain)
                    if chat.kind != .saved {
                        Button { confirmDelete = true } label: {
                            SettingsRow(icon: "trash", title: settings.t("delete_chat"), iconTint: p.danger)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 10)
            }
            .padding(16)
        }
        .background(p.bg.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .confirmationDialog(settings.t("delete_chat"), isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(settings.t("delete"), role: .destructive) {
                dismiss()
                router.back()
                service.deleteChat(chat)
            }
        }
    }
}
