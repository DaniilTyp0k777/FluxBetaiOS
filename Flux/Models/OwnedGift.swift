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
    // Unique (upgraded) gift: names from plush_pepe.json, number like #1234, owner at upgrade time.
    var nftModel: String? = nil
    var nftBackdrop: String? = nil
    var nftPattern: String? = nil
    var nftNumber: Int? = nil
    var nftOwnerName: String? = nil
    var upgradedAt: Date? = nil
    // Locally generated stats (cdn/api have no supply or value data) and profile flags.
    var nftIssued: Int? = nil
    var nftTotal: Int? = nil
    var nftValue: Double? = nil // legacy, unused
    var nftValueStars: Int? = nil
    var wornFlag: Bool? = nil
    var hiddenFlag: Bool? = nil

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
