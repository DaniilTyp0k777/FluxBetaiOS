import Foundation
import SwiftData

/// A gift received by an account (replaces `tg_gifts`, `tg_pinned_gifts`, `tg_gift_upgrade`).
@Model
final class OwnedGift {
    @Attribute(.unique) var id: UUID
    var catalogID: String
    var ownerID: UUID
    var senderID: UUID?
    var senderName: String
    var note: String
    var serial: Int
    var variant: String?
    var isPinned: Bool
    var createdAt: Date

    init(catalogID: String, ownerID: UUID, senderID: UUID?, senderName: String, note: String, serial: Int) {
        self.id = UUID()
        self.catalogID = catalogID
        self.ownerID = ownerID
        self.senderID = senderID
        self.senderName = senderName
        self.note = note
        self.serial = serial
        self.variant = nil
        self.isPinned = false
        self.createdAt = Date()
    }
}
