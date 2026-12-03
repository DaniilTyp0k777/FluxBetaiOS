import Foundation
import SwiftData

enum ChatKind: String, CaseIterable {
    case direct, group, channel, saved
}

/// One row in an account's chat list. Each account owns its own copy of a conversation
/// (like the per-user threads the server used to return).
@Model
final class Chat {
    @Attribute(.unique) var id: UUID
    var ownerID: UUID
    var kindRaw: String
    var title: String
    var about: String
    var peerID: UUID?
    var memberIDs: [UUID]
    @Attribute(.externalStorage) var avatarData: Data?
    var lastMessageText: String
    var lastActivity: Date
    var unread: Int
    var isPinned: Bool
    var isMuted: Bool
    var draft: String

    init(ownerID: UUID, kind: ChatKind, title: String, peerID: UUID? = nil, about: String = "", memberIDs: [UUID] = []) {
        self.id = UUID()
        self.ownerID = ownerID
        self.kindRaw = kind.rawValue
        self.title = title
        self.about = about
        self.peerID = peerID
        self.memberIDs = memberIDs
        self.avatarData = nil
        self.lastMessageText = ""
        self.lastActivity = Date()
        self.unread = 0
        self.isPinned = false
        self.isMuted = false
        self.draft = ""
    }

    var kind: ChatKind {
        get { ChatKind(rawValue: kindRaw) ?? .direct }
        set { kindRaw = newValue.rawValue }
    }
}
