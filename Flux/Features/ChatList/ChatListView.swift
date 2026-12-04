import SwiftUI
import SwiftData

/// index.html .sidebar: search pill header, chat rows, footer "new message" button.
struct ChatListView: View {
    let me: Account
    @Query private var chats: [Chat]
    @StateObject private var vm = ChatListViewModel()
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var toasts: ToastCenter
    @Environment(\.modelContext) private var context
    @Environment(\.palette) private var p
    @FocusState private var searchFocused: Bool

    init(me: Account) {
        self.me = me
        let owner = me.id
        _chats = Query(filter: #Predicate<Chat> { $0.ownerID == owner },
                       sort: [SortDescriptor(\Chat.lastActivity, order: .reverse)])
    }

    private var service: ChatService { ChatService(context: context) }

    var body: some View {
        let visible = vm.visibleChats(chats, savedTitle: settings.t("saved_messages"))
        let people = vm.people(session: session, me: me, chats: chats)

        VStack(spacing: 0) {
            header
            if settings.showFolders && !vm.isSearching { folderBar }
            if visible.isEmpty && people.isEmpty {
                emptyState
            } else {
                list(visible, people: people)
            }
        }
        .background(p.surface.ignoresSafeArea())
        .overlay(alignment: .bottomTrailing) { newButton }
        .sheet(item: $vm.sheet) { sheet in
            switch sheet {
            case .contact: NewContactSheet(me: me)
            case .group: CreateGroupSheet(me: me, kind: .group)
            case .channel: CreateGroupSheet(me: me, kind: .channel)
            }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 10) {
            Button {
                Haptics.selection()
                router.open(.settings)
            } label: {
                AvatarView(title: me.name, data: me.avatarData, cacheKey: me.id.uuidString, size: 34)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(settings.t("settings"))

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14))
                    .foregroundStyle(p.muted)
                TextField("", text: $vm.query, prompt: Text(settings.t("search_or_start")).foregroundStyle(p.muted))
                    .font(.roboto(14, relativeTo: .subheadline))
                    .foregroundStyle(p.text)
                    .focused($searchFocused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                if vm.isSearching {
                    Button {
                        vm.query = ""
                        searchFocused = false
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(p.muted)
                    }
                    .accessibilityLabel(settings.t("cancel"))
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 15)
            .fluxGlass(Capsule(), fallbackTint: p.border.opacity(0.85))
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 10)
        .background(p.surface)
        .overlay(alignment: .bottom) { Rectangle().fill(p.border).frame(height: 1) }
    }

    private var folderBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            GlassGroup(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(ChatFolder.allCases) { folder in
                    let active = vm.folder == folder
                    let count = folder == .all ? 0 : chats.filter { folder.includes($0) && $0.unread > 0 }.count
                    Button {
                        Haptics.selection()
                        withAnimation(settings.spring) { vm.folder = folder }
                    } label: {
                        HStack(spacing: 5) {
                            Text(settings.t(folder.titleKey))
                            if count > 0 {
                                Text("\(count)")
                                    .font(.roboto(11, .medium))
                                    .padding(.horizontal, 5)
                                    .background(active ? Color.white.opacity(0.25) : p.border, in: Capsule())
                            }
                        }
                        .font(.roboto(13, .medium, relativeTo: .subheadline))
                        .foregroundStyle(active ? Color.white : p.muted)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .fluxGlass(Capsule(), tint: active ? p.accent : nil, interactive: true,
                                   fallbackTint: active ? p.accent : Color.clear)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 8)
            }
        }
        .overlay(alignment: .bottom) { Rectangle().fill(p.border).frame(height: 1) }
    }

    // MARK: List

    private func list(_ visible: [Chat], people: [Account]) -> some View {
        List {
            ForEach(visible) { chat in
                Button { open(chat) } label: {
                    ChatRow(chat: chat, savedTitle: settings.t("saved_messages"))
                }
                .buttonStyle(RowPressStyle())
                .listRowInsets(EdgeInsets())
                .listRowBackground(p.surface)
                .listRowSeparatorTint(p.border)
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        Haptics.medium()
                        withAnimation { service.deleteChat(chat) }
                    } label: { Label(settings.t("delete"), systemImage: "trash") }
                    Button {
                        service.toggleMute(chat)
                    } label: {
                        Label(settings.t(chat.isMuted ? "unmute" : "mute"),
                              systemImage: chat.isMuted ? "speaker.wave.2" : "speaker.slash")
                    }
                    .tint(Color(hex: 0x64748B))
                }
                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                    Button {
                        Haptics.selection()
                        if chat.unread > 0 { service.markRead(chat, reader: me) } else { service.markUnread(chat) }
                    } label: {
                        Label(settings.t(chat.unread > 0 ? "mark_read" : "mark_unread"),
                              systemImage: chat.unread > 0 ? "envelope.open" : "envelope.badge")
                    }
                    .tint(p.accent)
                    Button {
                        Haptics.selection()
                        withAnimation(settings.spring) { service.togglePin(chat) }
                    } label: {
                        Label(settings.t(chat.isPinned ? "unpin" : "pin"),
                              systemImage: chat.isPinned ? "pin.slash" : "pin")
                    }
                    .tint(Color(hex: 0x16A34A))
                }
            }

            if !people.isEmpty {
                Section {
                    ForEach(people) { person in
                        Button { startChat(with: person) } label: { PersonRow(account: person) }
                            .buttonStyle(RowPressStyle())
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(p.surface)
                            .listRowSeparatorTint(p.border)
                    }
                } header: {
                    Text(settings.t("global_search"))
                        .font(.roboto(12, .medium))
                        .foregroundStyle(p.muted)
                }
            }
            Color.clear.frame(height: 72)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.immediately)
        .environment(\.defaultMinListRowHeight, 1)
        .animation(settings.spring, value: visible.map(\.id))
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Spacer()
            if vm.isSearching {
                Text(settings.t("nothing_found"))
                    .font(.roboto(16, .medium))
                    .foregroundStyle(p.text)
                Text(settings.t("nothing_found_hint"))
                    .font(.roboto(14))
                    .foregroundStyle(p.muted)
                    .multilineTextAlignment(.center)
            } else {
                Text(settings.t("welcome_title"))
                    .font(.roboto(20, .bold, relativeTo: .title3))
                    .foregroundStyle(p.text)
                Text(settings.t("welcome_subtitle"))
                    .font(.roboto(14))
                    .foregroundStyle(p.muted)
            }
            Spacer()
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity)
    }

    // MARK: New message (.sidebar-action-btn)

    private var newButton: some View {
        Menu {
            Button { vm.sheet = .contact } label: { Label(settings.t("new_contact"), systemImage: "person.badge.plus") }
            Button { vm.sheet = .group } label: { Label(settings.t("new_group"), systemImage: "person.2") }
            Button { vm.sheet = .channel } label: { Label(settings.t("new_channel"), systemImage: "megaphone") }
        } label: {
            Image(systemName: "square.and.pencil")
                .font(.system(size: 20, weight: .regular))
                .foregroundStyle(p.text)
                .frame(width: 52, height: 52)
                .fluxGlass(RoundedRectangle(cornerRadius: Tokens.Radius.sidebarAction, style: .continuous),
                           interactive: true, fallbackTint: p.bg.opacity(0.55))
                .shadow(color: .black.opacity(0.25), radius: 10, y: 6)
        }
        .padding(.trailing, 16)
        .padding(.bottom, 12)
        .accessibilityLabel(settings.t("new_message"))
        .simultaneousGesture(TapGesture().onEnded { Haptics.light() })
    }

    // MARK: Actions

    private func open(_ chat: Chat) {
        Haptics.selection()
        searchFocused = false
        router.open(.chat(chat.id))
    }

    private func startChat(with person: Account) {
        let chat = service.openDirect(owner: me, peer: person)
        vm.query = ""
        open(chat)
    }
}

/// .chat-item: 12/15 padding, 50pt avatar, name 16/500, preview 14 muted, time 12, unread badge.
struct ChatRow: View {
    let chat: Chat
    let savedTitle: String
    @Environment(\.palette) private var p

    var body: some View {
        HStack(spacing: 0) {
            ChatAvatar(chat: chat)
                .padding(.trailing, 12)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(chat.kind == .saved ? savedTitle : chat.title)
                        .font(.roboto(16, .medium, relativeTo: .headline))
                        .foregroundStyle(p.text)
                        .lineLimit(1)
                    if chat.isMuted {
                        Image(systemName: "speaker.slash.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(p.muted)
                    }
                }
                Text(chat.lastMessageText.isEmpty ? " " : chat.lastMessageText)
                    .font(.roboto(14, relativeTo: .subheadline))
                    .foregroundStyle(p.muted)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 4) {
                Text(chat.lastActivity.chatListStamp)
                    .font(.roboto(12, relativeTo: .caption))
                    .foregroundStyle(p.muted)
                if chat.unread > 0 {
                    Text(chat.unread > 99 ? "99+" : "\(chat.unread)")
                        .font(.roboto(11, .medium, relativeTo: .caption2))
                        .foregroundStyle(.white)
                        .padding(.horizontal, chat.unread > 9 ? 6 : 0)
                        .frame(minWidth: Tokens.Size.badge, minHeight: Tokens.Size.badge)
                        .background(chat.isMuted ? Color(hex: 0x64748B) : p.accent, in: Capsule())
                        .transition(.scale.combined(with: .opacity))
                } else if chat.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 12))
                        .rotationEffect(.degrees(45))
                        .foregroundStyle(p.muted)
                        .frame(height: Tokens.Size.badge)
                } else {
                    Color.clear.frame(height: Tokens.Size.badge)
                }
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct PersonRow: View {
    let account: Account
    @Environment(\.palette) private var p

    var body: some View {
        HStack(spacing: 12) {
            AvatarView(title: account.name, data: account.avatarData, cacheKey: account.id.uuidString, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(account.name)
                    .font(.roboto(16, .medium, relativeTo: .headline))
                    .foregroundStyle(p.text)
                Text(account.handle)
                    .font(.roboto(13, relativeTo: .subheadline))
                    .foregroundStyle(p.accent)
            }
            Spacer()
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

/// Row hover/press state (.chat-item:hover -> border color).
struct RowPressStyle: ButtonStyle {
    @Environment(\.palette) private var p
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? p.border : Color.clear)
            .animation(.easeOut(duration: 0.2), value: configuration.isPressed)
    }
}
