import Foundation

enum ChatFolder: String, CaseIterable, Identifiable {
    case all, unread, personal, groups, channels
    var id: String { rawValue }
    var titleKey: String { "folder_\(rawValue)" }

    func includes(_ chat: Chat) -> Bool {
        switch self {
        case .all: return true
        case .unread: return chat.unread > 0
        case .personal: return chat.kind == .direct || chat.kind == .saved
        case .groups: return chat.kind == .group
        case .channels: return chat.kind == .channel
        }
    }
}

@MainActor
final class ChatListViewModel: ObservableObject {
    enum Sheet: String, Identifiable {
        case contact, group, channel
        var id: String { rawValue }
    }

    @Published var query = ""
    @Published var folder: ChatFolder = .all
    @Published var sheet: Sheet?
    @Published var showArchive = false

    var isSearching: Bool { !query.trimmed.isEmpty }

    /// Pinned first, then most recent. Search filters by title / last message.
    func visibleChats(_ chats: [Chat], savedTitle: String, archived: Set<String> = []) -> [Chat] {
        let q = query.trimmed.lowercased()
        let filtered = chats.filter { chat in
            let isArchived = archived.contains(chat.id.uuidString)
            // Search covers everything; otherwise the archive and the main list are separate.
            if q.isEmpty && isArchived != showArchive { return false }
            guard showArchive || folder.includes(chat) else { return false }
            guard !q.isEmpty else { return true }
            let title = chat.kind == .saved ? savedTitle : chat.title
            return title.lowercased().contains(q) || chat.lastMessageText.lowercased().contains(q)
        }
        return filtered.sorted { a, b in
            if a.isPinned != b.isPinned { return a.isPinned }
            return a.lastActivity > b.lastActivity
        }
    }

    /// Local directory results (replaces /api/users/search), skipping people already in a DM.
    func people(session: SessionStore, me: Account, chats: [Chat]) -> [Account] {
        guard isSearching else { return [] }
        let existing = Set(chats.compactMap { $0.kind == .direct ? $0.peerID : nil })
        return session.search(query, excluding: me.id).filter { !existing.contains($0.id) }
    }
}
