import SwiftUI
import SwiftData

/// Chat list: floating glass header (avatar, title capsule, archive), glass search capsule and
/// filter chips; rows scroll underneath. Swipes: pin / read on the left, delete / archive / mute
/// on the right. The "new chat" button lives in the floating tab bar row (MainView).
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
        let visible = vm.visibleChats(chats, savedTitle: settings.t("saved_messages"), archived: settings.archivedChats)
        let people = vm.people(session: session, me: me, chats: chats)
        let archived = chats.filter { settings.isArchived($0.id) }

        ZStack {
            p.bg.ignoresSafeArea()
            if visible.isEmpty && people.isEmpty && (vm.showArchive || archived.isEmpty || vm.isSearching) {
                emptyState
                    .safeAreaInset(edge: .top, spacing: 0) { header(archivedCount: archived.count) }
            } else {
                list(visible, people: people, archived: archived)
                    .safeAreaInset(edge: .top, spacing: 0) { header(archivedCount: archived.count) }
            }
        }
        .animation(settings.spring, value: vm.showArchive)
        .animation(settings.spring, value: vm.isSearching)
    }

    // MARK: Header

    private func header(archivedCount: Int) -> some View {
        VStack(spacing: 10) {
            GlassGroup(spacing: 10) {
                HStack(spacing: 10) {
                    Group {
                        if vm.showArchive {
                            GlassCircleButton(systemName: "chevron.left", size: 44) {
                                withAnimation(settings.spring) { vm.showArchive = false }
                            }
                            .accessibilityLabel(settings.t("back"))
                        } else {
                            Button {
                                router.select(.settings)
                            } label: {
                                AvatarView(title: me.name, data: me.avatarData, cacheKey: me.id.uuidString, size: 36)
                                    .frame(width: 44, height: 44)
                                    .fluxGlass(Circle(), interactive: true, fallbackTint: p.glassFill)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(PressableStyle())
                            .accessibilityLabel(settings.t("settings"))
                        }
                    }
                    .frame(width: 44, height: 44)

                    Spacer(minLength: 0)
                    Text(settings.t(vm.showArchive ? "archived_chats" : "tab_chats"))
                        .font(.roboto(17, .bold, relativeTo: .headline))
                        .foregroundStyle(p.text)
                        .contentTransition(.opacity)
                        .padding(.horizontal, 20)
                        .frame(height: 40)
                        .fluxGlass(Capsule(), fallbackTint: p.glassFill)
                    Spacer(minLength: 0)

                    GlassCircleButton(systemName: "archivebox", size: 44) {
                        withAnimation(settings.spring) { vm.showArchive = true }
                    }
                    .accessibilityLabel(settings.t("archived_chats"))
                    .opacity(archivedCount > 0 && !vm.showArchive ? 1 : 0)
                    .scaleEffect(archivedCount > 0 && !vm.showArchive ? 1 : 0.6)
                    .allowsHitTesting(archivedCount > 0 && !vm.showArchive)
                    .frame(width: 44, height: 44)
                }
            }
            searchField
            if settings.showFolders && !vm.isSearching && !vm.showArchive { folderBar }
        }
        .padding(.top, 4)
        .padding(.bottom, 8)
        .background {
            LinearGradient(stops: [.init(color: p.bg, location: 0), .init(color: p.bg.opacity(0.92), location: 0.6),
                                   .init(color: p.bg.opacity(0), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(p.muted)
            TextField("", text: $vm.query, prompt: Text(settings.t("search")).foregroundStyle(p.muted))
                .font(.roboto(15, relativeTo: .subheadline))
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
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(p.muted)
                        .frame(width: 28, height: 28)
                        .contentShape(Circle())
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(settings.t("cancel"))
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 42)
        .fluxGlass(Capsule(), fallbackTint: p.glassFill)
        .padding(.horizontal, 16)
    }

    private var folderBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            GlassGroup(spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(ChatFolder.allCases) { folder in
                        chip(folder)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 2)
            }
        }
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private func chip(_ folder: ChatFolder) -> some View {
        let active = vm.folder == folder
        let count = folder == .all ? 0
            : chats.filter { folder.includes($0) && $0.unread > 0 && !settings.isArchived($0.id) }.count
        return Button {
            Haptics.selection()
            withAnimation(settings.spring) { vm.folder = folder }
        } label: {
            HStack(spacing: 5) {
                Text(settings.t(folder.titleKey))
                if count > 0 {
                    Text("\(count)")
                        .font(.roboto(11, .bold))
                        .foregroundStyle(active ? p.accent : Color.white)
                        .padding(.horizontal, 5)
                        .frame(minWidth: 17, minHeight: 17)
                        .background(active ? Color.white : p.accent, in: Capsule())
                }
            }
            .font(.roboto(13, .medium, relativeTo: .subheadline))
            .foregroundStyle(active ? Color.white : p.text)
            .padding(.horizontal, 14)
            .frame(height: 34)
            .fluxGlass(Capsule(), tint: active ? p.accent : nil, interactive: true,
                       fallbackTint: active ? p.accent : p.glassFill)
            .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
    }

    // MARK: List

    private func list(_ visible: [Chat], people: [Account], archived: [Chat]) -> some View {
        List {
            if !vm.showArchive && !vm.isSearching && !archived.isEmpty {
                Button {
                    Haptics.selection()
                    withAnimation(settings.spring) { vm.showArchive = true }
                } label: {
                    ArchiveRow(count: archived.count, unread: archived.filter { $0.unread > 0 }.count)
                }
                .buttonStyle(RowPressStyle())
                .modifier(ChatRowChrome())
            }
            ForEach(visible) { chat in
                Button { open(chat) } label: {
                    ChatRow(chat: chat, savedTitle: settings.t("saved_messages"))
                }
                .buttonStyle(RowPressStyle())
                .modifier(ChatRowChrome())
                .transition(.asymmetric(insertion: .opacity.combined(with: .move(edge: .top)), removal: .opacity))
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        Haptics.medium()
                        withAnimation(settings.spring) { service.deleteChat(chat) }
                    } label: { Label(settings.t("delete"), systemImage: "trash.fill") }
                    Button {
                        Haptics.medium()
                        let wasArchived = settings.isArchived(chat.id)
                        withAnimation(settings.spring) { settings.toggleArchive(chat.id) }
                        if !wasArchived { toasts.show(settings.t("chat_archived")) }
                    } label: {
                        Label(settings.t(settings.isArchived(chat.id) ? "unarchive" : "archive"),
                              systemImage: settings.isArchived(chat.id) ? "tray.and.arrow.up.fill" : "archivebox.fill")
                    }
                    .tint(Color(hex: 0xF59E0B))
                    Button {
                        Haptics.selection()
                        service.toggleMute(chat)
                    } label: {
                        Label(settings.t(chat.isMuted ? "unmute" : "mute"),
                              systemImage: chat.isMuted ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    }
                    .tint(Color(hex: 0x64748B))
                }
                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                    Button {
                        Haptics.medium()
                        withAnimation(settings.spring) { service.togglePin(chat) }
                    } label: {
                        Label(settings.t(chat.isPinned ? "unpin" : "pin"),
                              systemImage: chat.isPinned ? "pin.slash.fill" : "pin.fill")
                    }
                    .tint(Color(hex: 0x16A34A))
                    Button {
                        Haptics.selection()
                        if chat.unread > 0 { service.markRead(chat, reader: me) } else { service.markUnread(chat) }
                    } label: {
                        Label(settings.t(chat.unread > 0 ? "mark_read" : "mark_unread"),
                              systemImage: chat.unread > 0 ? "envelope.open.fill" : "envelope.badge.fill")
                    }
                    .tint(p.accent)
                }
            }

            if !people.isEmpty {
                Section {
                    ForEach(people) { person in
                        Button { startChat(with: person) } label: { PersonRow(account: person) }
                            .buttonStyle(RowPressStyle())
                            .modifier(ChatRowChrome())
                    }
                } header: {
                    Text(settings.t("global_search"))
                        .font(.roboto(12, .medium))
                        .foregroundStyle(p.muted)
                }
            }
            Color.clear.frame(height: 96)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.immediately)
        .environment(\.defaultMinListRowHeight, 1)
        .animation(settings.spring, value: visible.map(\.id))
        .animation(settings.spring, value: visible.map(\.isPinned))
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: vm.isSearching ? "magnifyingglass" : "bubble.left.and.bubble.right")
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(p.accent)
                .frame(width: 76, height: 76)
                .fluxGlass(Circle(), fallbackTint: p.glassFill)
                .padding(.bottom, 6)
            if vm.isSearching {
                Text(settings.t("nothing_found"))
                    .font(.roboto(17, .medium))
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
                    .multilineTextAlignment(.center)
            }
            Spacer()
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity)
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

/// Shared list-row chrome: no insets, theme background, separator starting after the avatar.
private struct ChatRowChrome: ViewModifier {
    @Environment(\.palette) private var p
    func body(content: Content) -> some View {
        content
            .listRowInsets(EdgeInsets())
            .listRowBackground(p.bg)
            .listRowSeparatorTint(p.border.opacity(0.7))
            .alignmentGuide(.listRowSeparatorLeading) { _ in 78 }
    }
}

/// Avatar, title, last message, time, unread badge / pin.
struct ChatRow: View {
    let chat: Chat
    let savedTitle: String
    @Environment(\.palette) private var p

    var body: some View {
        HStack(spacing: 0) {
            ChatAvatar(chat: chat, size: 54)
                .padding(.trailing, 12)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    if chat.kind == .group || chat.kind == .channel {
                        Image(systemName: chat.kind == .group ? "person.2.fill" : "megaphone.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(p.muted)
                    }
                    Text(chat.kind == .saved ? savedTitle : chat.title)
                        .font(.roboto(16, .medium, relativeTo: .headline))
                        .foregroundStyle(p.text)
                        .lineLimit(1)
                    if chat.isMuted {
                        Image(systemName: "speaker.slash.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(p.muted)
                    }
                    Spacer(minLength: 6)
                    Text(chat.lastActivity.chatListStamp)
                        .font(.roboto(12, relativeTo: .caption))
                        .foregroundStyle(chat.unread > 0 && !chat.isMuted ? p.accent : p.muted)
                }
                HStack(alignment: .top, spacing: 6) {
                    Text(chat.lastMessageText.isEmpty ? " " : chat.lastMessageText)
                        .font(.roboto(14, relativeTo: .subheadline))
                        .foregroundStyle(p.muted)
                        .lineLimit(2, reservesSpace: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    trailingBadge
                }
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 14)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var trailingBadge: some View {
        if chat.unread > 0 {
            Text(chat.unread > 99 ? "99+" : "\(chat.unread)")
                .font(.roboto(12, .bold, relativeTo: .caption2))
                .foregroundStyle(.white)
                .padding(.horizontal, chat.unread > 9 ? 6 : 0)
                .frame(minWidth: 22, minHeight: 22)
                .background(chat.isMuted ? Color(hex: 0x94A3B8) : p.accent, in: Capsule())
                .padding(.top, 2)
                .transition(.scale.combined(with: .opacity))
        } else if chat.isPinned {
            Image(systemName: "pin.fill")
                .font(.system(size: 12))
                .rotationEffect(.degrees(45))
                .foregroundStyle(p.muted)
                .frame(width: 22, height: 22)
                .padding(.top, 2)
        }
    }
}

/// "Archived chats" entry at the top of the list.
private struct ArchiveRow: View {
    let count: Int
    let unread: Int
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.palette) private var p

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "archivebox.fill")
                .font(.system(size: 21))
                .foregroundStyle(.white)
                .frame(width: 54, height: 54)
                .background(Color(hex: 0x94A3B8), in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(settings.t("archived_chats"))
                    .font(.roboto(16, .medium))
                    .foregroundStyle(p.text)
                Text("\(count)")
                    .font(.roboto(14))
                    .foregroundStyle(p.muted)
            }
            Spacer()
            if unread > 0 {
                Text("\(unread)")
                    .font(.roboto(12, .bold))
                    .foregroundStyle(.white)
                    .frame(minWidth: 22, minHeight: 22)
                    .background(Color(hex: 0x94A3B8), in: Capsule())
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 14)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}

struct PersonRow: View {
    let account: Account
    @Environment(\.palette) private var p

    var body: some View {
        HStack(spacing: 12) {
            AvatarView(title: account.name, data: account.avatarData, cacheKey: account.id.uuidString, size: 54)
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
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}

/// Row press state: a light theme-tinted wash over the whole row.
struct RowPressStyle: ButtonStyle {
    @Environment(\.palette) private var p
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(p.text.opacity(configuration.isPressed ? 0.06 : 0))
            .animation(.easeOut(duration: 0.18), value: configuration.isPressed)
    }
}
