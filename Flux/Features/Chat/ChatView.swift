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
    }

    private var service: ChatService { ChatService(context: context) }

    var body: some View {
        if let chat = chatResults.first {
            content(chat)
        } else {
            p.chatBackground.ignoresSafeArea()
                .onAppear { router.back() }
        }
    }

    private func content(_ chat: Chat) -> some View {
        VStack(spacing: 0) {
            ChatHeaderBar(chat: chat, me: me, title: title(chat), subtitle: subtitle(chat), vm: vm,
                          onBack: { router.back() })
            messageList(chat)
        }
        .background(p.chatBackground.ignoresSafeArea())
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
                LazyVStack(spacing: 4) {
                    if visible.isEmpty {
                        Text(vm.isSearching ? settings.t("nothing_found")
                             : String(format: settings.t("conversation_start"), title(chat)))
                            .font(.roboto(14))
                            .foregroundStyle(p.muted)
                            .multilineTextAlignment(.center)
                            .padding(.top, 50)
                            .padding(.horizontal, 24)
                    }
                    ForEach(items) { item in
                        switch item {
                        case .day(let date):
                            DayChip(date: date)
                        case .message(let m):
                            MessageBubble(
                                message: m,
                                isOutgoing: m.senderID == me.id,
                                showSender: showSenders && m.senderID != me.id,
                                fontSize: settings.messageFontSize,
                                radius: settings.bubbleRadius,
                                onReply: { reply(to: m) },
                                onDelete: { withAnimation(settings.spring) { service.delete(m, in: chat) } },
                                onShare: { if let url = FileExport.write(m) { vm.shareFile = SharedFile(url: url) } }
                            )
                            .id(m.id)
                            .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity), removal: .opacity))
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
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

/// .chat-header with search / call / details / more actions.
private struct ChatHeaderBar: View {
    let chat: Chat
    let me: Account
    let title: String
    let subtitle: String
    @ObservedObject var vm: ChatViewModel
    var onBack: () -> Void

    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var toasts: ToastCenter
    @Environment(\.modelContext) private var context
    @Environment(\.palette) private var p
    @FocusState private var searchFocused: Bool
    @State private var confirmClear = false

    var body: some View {
        HStack(spacing: 7) {
            HeaderIconButton(systemName: "chevron.left", label: settings.t("back"), action: onBack)
                .foregroundStyle(p.text)
            if vm.isSearching {
                TextField("", text: $vm.searchQuery, prompt: Text(settings.t("search")).foregroundStyle(p.muted))
                    .font(.roboto(15))
                    .foregroundStyle(p.text)
                    .focused($searchFocused)
                    .submitLabel(.search)
                    .onAppear { searchFocused = true }
                Button(settings.t("cancel")) {
                    withAnimation(settings.spring) {
                        vm.isSearching = false
                        vm.searchQuery = ""
                    }
                }
                .font(.roboto(15))
                .foregroundStyle(p.accent)
                .padding(.trailing, 8)
            } else {
                Button { vm.showInfo = true } label: {
                    HStack(spacing: 10) {
                        ChatAvatar(chat: chat, size: 38)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(title)
                                .font(.roboto(16, .medium, relativeTo: .headline))
                                .foregroundStyle(p.text)
                                .lineLimit(1)
                            if !subtitle.isEmpty {
                                Text(subtitle)
                                    .font(.roboto(12, relativeTo: .caption))
                                    .foregroundStyle(p.muted)
                                    .lineLimit(1)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                HStack(spacing: 1) {
                    HeaderIconButton(systemName: "magnifyingglass", label: settings.t("search")) {
                        withAnimation(settings.spring) { vm.isSearching = true }
                    }
                    HeaderIconButton(systemName: "phone", label: settings.t("call")) {
                        toasts.show(settings.t("calls_unavailable"))
                    }
                    Menu {
                        Button { vm.showInfo = true } label: { Label(settings.t("chat_info"), systemImage: "info.circle") }
                        Button { ChatService(context: context).toggleMute(chat) } label: {
                            Label(settings.t(chat.isMuted ? "unmute" : "mute"),
                                  systemImage: chat.isMuted ? "speaker.wave.2" : "speaker.slash")
                        }
                        Button(role: .destructive) { confirmClear = true } label: {
                            Label(settings.t("clear_history"), systemImage: "eraser")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 19))
                            .rotationEffect(.degrees(90))
                            .frame(width: Tokens.Size.headerAction, height: Tokens.Size.headerAction)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(settings.t("more"))
                }
                .foregroundStyle(p.muted)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .frame(minHeight: Tokens.Size.headerHeight)
        .background(p.surface.ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottom) { Rectangle().fill(p.border).frame(height: 1) }
        .confirmationDialog(settings.t("clear_history_confirm"), isPresented: $confirmClear, titleVisibility: .visible) {
            Button(settings.t("clear_history"), role: .destructive) {
                ChatService(context: context).clearHistory(chat)
                Haptics.medium()
            }
        }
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
            .foregroundStyle(.white.opacity(0.9))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.black.opacity(p.isLight ? 0.18 : 0.3), in: Capsule())
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
    }
}
