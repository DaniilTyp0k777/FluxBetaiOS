import Foundation
import SwiftData

struct OutgoingMessage {
    var kind: MessageKind = .text
    var text: String = ""
    var payload: Data? = nil
    var fileName: String? = nil
    var fileSize: Int = 0
    var duration: Double = 0
    var giftCatalogID: String? = nil
    var replyTo: Message? = nil
}

/// Local replacement for /api/messages/*. A DM between two accounts on this device is
/// delivered into the peer's own chat; statuses move sent -> delivered -> read without a network.
@MainActor
struct ChatService {
    let context: ModelContext

    // MARK: Chats

    func chat(id: UUID) -> Chat? {
        var d = FetchDescriptor<Chat>(predicate: #Predicate<Chat> { $0.id == id })
        d.fetchLimit = 1
        return try? context.fetch(d).first
    }

    func directChat(owner: UUID, peer: UUID) -> Chat? {
        let peerID: UUID? = peer
        var d = FetchDescriptor<Chat>(predicate: #Predicate<Chat> { $0.ownerID == owner && $0.peerID == peerID })
        d.fetchLimit = 1
        return try? context.fetch(d).first
    }

    @discardableResult
    func ensureSavedMessages(for owner: Account) -> Chat {
        if let existing = directChat(owner: owner.id, peer: owner.id) { return existing }
        let chat = Chat(ownerID: owner.id, kind: .saved, title: "", peerID: owner.id)
        context.insert(chat)
        try? context.save()
        return chat
    }

    @discardableResult
    func openDirect(owner: Account, peer: Account) -> Chat {
        if peer.id == owner.id { return ensureSavedMessages(for: owner) }
        if let existing = directChat(owner: owner.id, peer: peer.id) { return existing }
        let chat = Chat(ownerID: owner.id, kind: .direct, title: peer.name, peerID: peer.id)
        chat.avatarData = peer.avatarData
        context.insert(chat)
        try? context.save()
        return chat
    }

    @discardableResult
    func createGroup(owner: Account, kind: ChatKind, title: String, about: String, members: [UUID]) -> Chat {
        let chat = Chat(ownerID: owner.id, kind: kind, title: title.trimmed, about: about.trimmed, memberIDs: members)
        context.insert(chat)
        let system = Message(chatID: chat.id, senderID: owner.id, senderName: owner.name, kind: .text,
                             text: "", status: .read)
        system.text = kind == .channel ? "Channel created" : "Group created"
        context.insert(system)
        chat.lastMessageText = system.text
        try? context.save()
        return chat
    }

    func togglePin(_ chat: Chat) {
        chat.isPinned.toggle()
        try? context.save()
    }

    func toggleMute(_ chat: Chat) {
        chat.isMuted.toggle()
        try? context.save()
    }

    func markUnread(_ chat: Chat) {
        chat.unread = max(chat.unread, 1)
        try? context.save()
    }

    func clearHistory(_ chat: Chat) {
        let id = chat.id
        let msgs = (try? context.fetch(FetchDescriptor<Message>(predicate: #Predicate<Message> { $0.chatID == id }))) ?? []
        msgs.forEach { context.delete($0) }
        chat.lastMessageText = ""
        chat.unread = 0
        try? context.save()
    }

    func deleteChat(_ chat: Chat) {
        clearHistory(chat)
        context.delete(chat)
        try? context.save()
    }

    // MARK: Messages

    @discardableResult
    func send(_ draft: OutgoingMessage, in chat: Chat, from sender: Account) -> Message {
        let isSaved = chat.kind == .saved
        let message = makeMessage(draft, chatID: chat.id, sender: sender, status: isSaved ? .read : .sent)
        context.insert(message)
        touch(chat, with: message)

        var peerChat: Chat?
        if chat.kind == .direct, let peerID = chat.peerID, peerID != sender.id,
           let peer = accountByID(peerID) {
            let target = openDirect(owner: peer, peer: sender)
            let copy = makeMessage(draft, chatID: target.id, sender: sender, status: .incoming)
            copy.createdAt = message.createdAt
            context.insert(copy)
            touch(target, with: copy)
            if !target.isMuted { target.unread += 1 }
            peerChat = target
        }
        try? context.save()

        if !isSaved {
            let delivered = peerChat != nil || chat.kind != .direct
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 450_000_000)
                if delivered, message.status == .sent {
                    message.status = .delivered
                    try? context.save()
                }
            }
        }
        return message
    }

    /// Opening a chat clears its badge and marks the peer's copies as read (blue ticks).
    func markRead(_ chat: Chat, reader: Account) {
        if chat.unread != 0 { chat.unread = 0 }
        guard chat.kind == .direct, let peerID = chat.peerID,
              let peerChat = directChat(owner: peerID, peer: reader.id) else {
            try? context.save()
            return
        }
        let pcid = peerChat.id
        let unreadRaw = DeliveryStatus.read.rawValue
        let pending = (try? context.fetch(FetchDescriptor<Message>(predicate: #Predicate<Message> {
            $0.chatID == pcid && $0.senderID == peerID && $0.statusRaw != unreadRaw
        }))) ?? []
        for m in pending { m.status = .read }
        try? context.save()
    }

    func delete(_ message: Message, in chat: Chat) {
        context.delete(message)
        try? context.save()
        let id = chat.id
        var d = FetchDescriptor<Message>(predicate: #Predicate<Message> { $0.chatID == id },
                                         sortBy: [SortDescriptor(\Message.createdAt, order: .reverse)])
        d.fetchLimit = 1
        let last = try? context.fetch(d).first
        chat.lastMessageText = last.map(previewText) ?? ""
        try? context.save()
    }

    func previewText(_ m: Message) -> String {
        switch m.kind {
        case .text: return m.text
        case .image: return m.text.isEmpty ? "Photo" : "Photo, " + m.text
        case .file: return m.fileName ?? "File"
        case .voice: return "Voice message " + m.duration.clock
        case .gift: return "Gift: " + (GiftCatalog.find(m.giftCatalogID)?.title ?? "")
        }
    }

    // MARK: Private

    private func accountByID(_ id: UUID) -> Account? {
        var d = FetchDescriptor<Account>(predicate: #Predicate<Account> { $0.id == id })
        d.fetchLimit = 1
        return try? context.fetch(d).first
    }

    private func makeMessage(_ draft: OutgoingMessage, chatID: UUID, sender: Account, status: DeliveryStatus) -> Message {
        let m = Message(chatID: chatID, senderID: sender.id, senderName: sender.name, kind: draft.kind,
                        text: draft.text, status: status)
        m.payload = draft.payload
        m.fileName = draft.fileName
        m.fileSize = draft.fileSize
        m.duration = draft.duration
        m.giftCatalogID = draft.giftCatalogID
        if let reply = draft.replyTo {
            m.replySender = reply.senderName
            m.replyText = previewText(reply)
        }
        return m
    }

    private func touch(_ chat: Chat, with message: Message) {
        chat.lastMessageText = previewText(message)
        chat.lastActivity = message.createdAt
    }
}
