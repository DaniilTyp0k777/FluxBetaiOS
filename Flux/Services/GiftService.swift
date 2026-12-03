import Foundation
import SwiftData

enum GiftError: Error {
    case notEnoughStars, soldOut, notUpgradable

    var key: String {
        switch self {
        case .notEnoughStars: return "not_enough_stars"
        case .soldOut: return "gift_sold_out"
        case .notUpgradable: return "gift_not_upgradable"
        }
    }
}

/// Limited stock counters (tg_gift_stock / tg_gift_serial_next). Device-wide, like the server's giftStocks.
enum GiftStock {
    private static func key(_ id: String) -> String { "gift.sold.\(id)" }

    static func sold(_ gift: GiftDefinition) -> Int {
        UserDefaults.standard.integer(forKey: key(gift.id))
    }

    static func remaining(_ gift: GiftDefinition) -> Int? {
        guard let limit = gift.limit else { return nil }
        return max(0, limit - sold(gift))
    }

    static func allocateSerial(_ gift: GiftDefinition) -> Int {
        let next = sold(gift) + 1
        UserDefaults.standard.set(next, forKey: key(gift.id))
        return next
    }
}

@MainActor
struct GiftService {
    let context: ModelContext

    @discardableResult
    func send(_ gift: GiftDefinition, from sender: Account, to recipient: Account, note: String) throws -> OwnedGift {
        guard sender.stars >= gift.price else { throw GiftError.notEnoughStars }
        if let left = GiftStock.remaining(gift), left <= 0 { throw GiftError.soldOut }
        sender.stars -= gift.price
        let serial = gift.isLimited ? GiftStock.allocateSerial(gift) : 0
        let owned = OwnedGift(catalogID: gift.id, ownerID: recipient.id, senderID: sender.id,
                              senderName: sender.name, note: note.trimmed, serial: serial)
        context.insert(owned)

        let chats = ChatService(context: context)
        let chat = chats.openDirect(owner: sender, peer: recipient)
        chats.send(OutgoingMessage(kind: .gift, text: note.trimmed, giftCatalogID: gift.id), in: chat, from: sender)
        try? context.save()
        return owned
    }

    func upgrade(_ owned: OwnedGift, payer: Account) throws {
        guard let def = GiftCatalog.find(owned.catalogID), def.isUpgradable, owned.variant == nil else {
            throw GiftError.notUpgradable
        }
        guard payer.stars >= GiftCatalog.upgradePrice else { throw GiftError.notEnoughStars }
        payer.stars -= GiftCatalog.upgradePrice
        owned.variant = def.variants.randomElement()
        try? context.save()
    }

    func togglePin(_ owned: OwnedGift) {
        owned.isPinned.toggle()
        try? context.save()
    }

    func convertToStars(_ owned: OwnedGift, owner: Account) {
        guard let def = GiftCatalog.find(owned.catalogID) else { return }
        owner.stars += max(1, def.price * 85 / 100)
        context.delete(owned)
        try? context.save()
    }
}
