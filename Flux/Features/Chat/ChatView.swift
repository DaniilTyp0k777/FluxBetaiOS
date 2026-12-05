import SwiftUI
import SwiftData
import PhotosUI
import UniformTypeIdentifiers

/// index.html .chat-area: header, message list (#0E1621), input bar (#17212B).
struct ChatView: View {
    let chatID: UUID
    let me: Account

    @Query private var chatResults: [Chat]
    @Query private var messages: [Message]
    @Query private var ownerChats: [Chat]
    @StateObject private var vm = ChatViewModel()
    @StateObject private var recorder = VoiceRecorder()
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var toasts: ToastCenter
    @Environment(\.modelContext) private var context
    @Environment(\.palette) private var p
    @Environment(\.dismiss) private var dismiss
    @FocusState private var inputFocused: Bool

    init(chatID: UUID, me: Account) {
        self.chatID = chatID
        self.me = me
        let id = chatID
        _chatResults = Query(filter: #Predicate<Chat> { $0.id == id })
        _messages = Query(filter: #Predicate<Message> { $0.chatID == id }, sort: [SortDescriptor(\Message.createdAt)])
        let owner = me.id
        _ownerChats = Query(filter: #Predicate<Chat> { $0.ownerID == owner })
    }

    private var service: ChatService { ChatService(context: context) }

    var body: some View {
        if let chat = chatResults.first {
            content(chat)
        } else {
            ChatWallpaper(animated: false)
                .onAppear { router.back() }
        }
    }

    private func content(_ chat: Chat) -> some View {
        let otherUnread = ownerChats.filter { $0.id != chat.id && $0.unread > 0 && !$0.isMuted }
            .reduce(0) { $0 + $1.unread }
        return messageList(chat)
        .safeAreaInset(edge: .top, spacing: 0) {
            ChatHeaderBar(chat: chat, me: me, title: title(chat), subtitle: subtitle(chat), vm: vm,
                          unread: otherUnread, onBack: { router.back() })
        }
        .background { ChatWallpaper(animated: settings.animatedWallpaper && !settings.reduceAnimations) }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if chat.kind != .channel || chat.ownerID == me.id {
                    InputBar(vm: vm, recorder: recorder, focused: $inputFocused,
                             onSend: { vm.sendText(chat: chat, me: me, service: service) },
                             onVoiceDone: { data, duration in
                                 vm.sendVoice(data, duration: duration, chat: chat, me: me, service: service)
                             },
                             onMicDenied: { toasts.show(settings.t("mic_denied"), .error) })
                }
                if vm.showEmoji {
                    EmojiPanel { emoji in vm.draft += emoji }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .background(alignment: .bottom) {
                LinearGradient(colors: [p.chatBackground.opacity(0), p.chatBackground.opacity(0.55)],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
            .animation(settings.spring, value: vm.showEmoji)
        }
        .photosPicker(isPresented: $vm.showPhotoPicker, selection: $vm.photoItems, maxSelectionCount: 10, matching: .images)
        .onChange(of: vm.photoItems) { _, items in
            guard !items.isEmpty else { return }
            Task { await vm.sendPhotos(chat: chat, me: me, service: service) }
        }
        .fileImporter(isPresented: $vm.showFileImporter, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { vm.sendFiles(urls, chat: chat, me: me, service: service) }
        }
        .sheet(item: $vm.shareFile) { file in ActivityView(items: [file.url]) }
        .sheet(isPresented: $vm.showInfo) { ChatInfoSheet(chat: chat, me: me) }
        .onAppear {
            vm.draft = chat.draft
            service.markRead(chat, reader: me)
        }
        .onDisappear {
            chat.draft = vm.draft
            if recorder.isRecording { _ = recorder.stop(keep: false) }
        }
        .onChange(of: messages.count) { _, _ in
            if chat.unread > 0 { service.markRead(chat, reader: me) }
        }
    }

    // MARK: Messages

    private func messageList(_ chat: Chat) -> some View {
        let visible = vm.filter(messages)
        let items = ChatItem.build(visible)
        let showSenders = chat.kind == .group
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    if visible.isEmpty {
                        Text(vm.isSearching ? settings.t("nothing_found")
                             : String(format: settings.t("conversation_start"), title(chat)))
                            .font(.roboto(14, .medium))
                            .foregroundStyle(p.text)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .fluxGlass(RoundedRectangle(cornerRadius: 18, style: .continuous), fallbackTint: p.glassFill)
                            .padding(.top, 60)
                            .padding(.horizontal, 32)
                    }
                    ForEach(items) { item in
                        switch item {
                        case .day(let date):
                            DayChip(date: date)
                        case .message(let m, let top, let bottom):
                            let outgoing = m.senderID == me.id
                            MessageBubble(
                                message: m,
                                isOutgoing: outgoing,
                                showSender: showSenders && !outgoing && !top,
                                fontSize: settings.messageFontSize,
                                radius: settings.bubbleRadius,
                                groupedTop: top,
                                groupedBottom: bottom,
                                onReply: { reply(to: m) },
                                onDelete: { withAnimation(settings.spring) { service.delete(m, in: chat) } },
                                onShare: { if let url = FileExport.write(m) { vm.shareFile = SharedFile(url: url) } }
                            )
                            .padding(.top, top ? 2 : 7)
                            .id(m.id)
                            .transition(.asymmetric(
                                insertion: .scale(scale: 0.8, anchor: outgoing ? .bottomTrailing : .bottomLeading)
                                    .combined(with: .opacity),
                                removal: .opacity))
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 8)
                .animation(.spring(response: 0.36, dampingFraction: 0.78), value: messages.last?.id)
            }
            .defaultScrollAnchor(.bottom)
            .scrollDismissesKeyboard(.interactively)
            .onTapGesture {
                inputFocused = false
                if vm.showEmoji { vm.showEmoji = false }
            }
            .onChange(of: messages.last?.id) { _, last in
                guard let last else { return }
                withAnimation(settings.spring) { proxy.scrollTo(last, anchor: .bottom) }
            }
        }
    }

    private func reply(to m: Message) {
        Haptics.light()
        withAnimation(settings.spring) { vm.replyTo = m }
        inputFocused = true
    }

    // MARK: Titles

    private func title(_ chat: Chat) -> String {
        chat.kind == .saved ? settings.t("saved_messages") : chat.title
    }

    private func subtitle(_ chat: Chat) -> String {
        switch chat.kind {
        case .saved: return ""
        case .direct: return settings.t("last_seen_recently")
        case .group: return String(format: settings.t("members_count"), chat.memberIDs.count + 1)
        case .channel: return String(format: settings.t("subscribers_count"), chat.memberIDs.count + 1)
        }
    }
}

/// Floating glass header: back capsule (with the unread count of other chats), centre capsule
/// (name + status, opens info), avatar circle (opens the chat menu). Search replaces the centre.
private struct ChatHeaderBar: View {
    let chat: Chat
    let me: Account
    let title: String
    let subtitle: String
    @ObservedObject var vm: ChatViewModel
    let unread: Int
    var onBack: () -> Void

    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var toasts: ToastCenter
    @Environment(\.modelContext) private var context
    @Environment(\.palette) private var p
    @FocusState private var searchFocused: Bool
    @State private var confirmClear = false

    var body: some View {
        GlassGroup(spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    Haptics.selection()
                    onBack()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 17, weight: .semibold))
                        if unread > 0 {
                            Text(unread > 99 ? "99+" : "\(unread)")
                                .font(.roboto(14, .medium).monospacedDigit())
                                .contentTransition(.numericText())
                        }
                    }
                    .foregroundStyle(p.text)
                    .padding(.horizontal, unread > 0 ? 14 : 0)
                    .frame(minWidth: 44, minHeight: 44)
                    .fluxGlass(Capsule(), interactive: true, fallbackTint: p.glassFill)
                    .contentShape(Capsule())
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(settings.t("back"))

                if vm.isSearching {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass").foregroundStyle(p.muted)
                        TextField("", text: $vm.searchQuery, prompt: Text(settings.t("search")).foregroundStyle(p.muted))
                            .font(.roboto(15))
                            .foregroundStyle(p.text)
                            .focused($searchFocused)
                            .submitLabel(.search)
                            .onAppear { searchFocused = true }
                    }
                    .padding(.horizontal, 14)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .fluxGlass(Capsule(), fallbackTint: p.glassFill)
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))

                    Button {
                        withAnimation(settings.spring) {
                            vm.isSearching = false
                            vm.searchQuery = ""
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(p.text)
                            .frame(width: 44, height: 44)
                            .fluxGlass(Circle(), interactive: true, fallbackTint: p.glassFill)
                            .contentShape(Circle())
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityLabel(settings.t("cancel"))
                } else {
                    Button { vm.showInfo = true } label: {
                        VStack(spacing: 1) {
                            Text(title)
                                .font(.roboto(15, .medium, relativeTo: .headline))
                                .foregroundStyle(p.text)
                                .lineLimit(1)
                            if !subtitle.isEmpty {
                                Text(subtitle)
                                    .font(.roboto(12, relativeTo: .caption))
                                    .foregroundStyle(p.muted)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .fluxGlass(Capsule(), interactive: true, fallbackTint: p.glassFill)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(PressableStyle())
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))

                    GlassMenuButton(accessibilityLabel: settings.t("more"), items: menuItems) {
                        ChatAvatar(chat: chat, size: 40)
                            .padding(2)
                            .fluxGlass(Circle(), interactive: true, fallbackTint: p.glassFill)
                            .contentShape(Circle())
                    }
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 2)
        .padding(.bottom, 8)
        .background {
            LinearGradient(colors: [p.chatBackground.opacity(0.6), p.chatBackground.opacity(0)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
        }
        .animation(settings.spring, value: vm.isSearching)
        .confirmationDialog(settings.t("clear_history_confirm"), isPresented: $confirmClear, titleVisibility: .visible) {
            Button(settings.t("clear_history"), role: .destructive) {
                ChatService(context: context).clearHistory(chat)
                Haptics.medium()
            }
        }
    }

    private func menuItems() -> [GlassMenuItem] {
        [
            GlassMenuItem(title: settings.t("chat_info"), systemImage: "info.circle") { vm.showInfo = true },
            GlassMenuItem(title: settings.t("search"), systemImage: "magnifyingglass") {
                withAnimation(settings.spring) { vm.isSearching = true }
            },
            GlassMenuItem(title: settings.t("call"), systemImage: "phone") {
                toasts.show(settings.t("calls_unavailable"))
            },
            GlassMenuItem(title: settings.t(chat.isMuted ? "unmute" : "mute"),
                          systemImage: chat.isMuted ? "speaker.wave.2" : "speaker.slash") {
                ChatService(context: context).toggleMute(chat)
            },
            GlassMenuItem(title: settings.t("clear_history"), systemImage: "eraser", destructive: true) {
                confirmClear = true
            },
        ]
    }
}

private struct DayChip: View {
    let date: Date
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.palette) private var p

    var body: some View {
        let cal = Calendar.current
        let text: String = cal.isDateInToday(date) ? settings.t("today")
            : cal.isDateInYesterday(date) ? settings.t("yesterday")
            : Formatters.dayHeader.string(from: date)
        Text(text)
            .font(.roboto(12, .medium, relativeTo: .caption))
            .foregroundStyle(p.text.opacity(0.85))
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .fluxGlass(Capsule(), fallbackTint: p.glassFill)
            .frame(maxWidth: .infinity)
            .padding(.top, 10)
            .padding(.bottom, 4)
    }
}
