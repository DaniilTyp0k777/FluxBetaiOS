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

    /// Returns the rolled look for unique (NFT) gifts, nil for variant gifts. Saved before the animation starts.
    @discardableResult
    func upgrade(_ owned: OwnedGift, payer: Account) throws -> NFTLook? {
        guard let def = GiftCatalog.find(owned.catalogID), def.isUpgradable else { throw GiftError.notUpgradable }
        if def.nft {
            guard owned.nftModel == nil else { throw GiftError.notUpgradable }
        } else {
            guard owned.variant == nil else { throw GiftError.notUpgradable }
        }
        guard payer.stars >= GiftCatalog.upgradePrice else { throw GiftError.notEnoughStars }

        if def.nft {
            guard let look = PlushPepe.shared.roll() else { throw GiftError.notUpgradable }
            payer.stars -= GiftCatalog.upgradePrice
            owned.nftModel = look.model.name
            owned.nftBackdrop = look.backdrop.name
            owned.nftPattern = look.pattern.name
            owned.nftNumber = allocateNumber(catalogID: owned.catalogID)
            owned.nftOwnerName = payer.name
            owned.upgradedAt = Date()
            applyStats(owned, look: look, def: def)
            try? context.save()
            return look
        }
        payer.stars -= GiftCatalog.upgradePrice
        owned.variant = def.variants.randomElement()
        try? context.save()
        return nil
    }

    /// Random unique number per collection on this device, shown as #1234.
    private func allocateNumber(catalogID: String) -> Int {
        let all = (try? context.fetch(FetchDescriptor<OwnedGift>())) ?? []
        let used = Set(all.filter { $0.catalogID == catalogID }.compactMap { $0.nftNumber })
        var number = Int.random(in: 1...NFTStats.supply)
        var attempts = 0
        while used.contains(number) && attempts < 20000 {
            number = Int.random(in: 1...NFTStats.supply)
            attempts += 1
        }
        return number
    }

    private func applyStats(_ owned: OwnedGift, look: NFTLook, def: GiftDefinition) {
        owned.nftTotal = NFTStats.supply
        owned.nftIssued = Int.random(in: (NFTStats.supply * 92 / 100)...(NFTStats.supply - 8))
        owned.nftValue = NFTStats.value(for: look, basePriceStars: def.price + GiftCatalog.upgradePrice)
    }

    /// Fills supply/value for gifts upgraded before these fields existed.
    func ensureStats(_ owned: OwnedGift) {
        guard owned.nftValue == nil, let look = owned.nftLook, let def = GiftCatalog.find(owned.catalogID) else { return }
        applyStats(owned, look: look, def: def)
        try? context.save()
    }

    func transfer(_ owned: OwnedGift, from sender: Account, to recipient: Account) {
        owned.ownerID = recipient.id
        owned.senderID = sender.id
        owned.senderName = sender.name
        owned.isPinned = false
        owned.isWorn = false
        owned.isHidden = false
        if owned.isNFT { owned.nftOwnerName = recipient.name }
        let chats = ChatService(context: context)
        let chat = chats.openDirect(owner: sender, peer: recipient)
        chats.send(OutgoingMessage(kind: .gift, text: "", giftCatalogID: owned.catalogID), in: chat, from: sender)
        try? context.save()
    }

    func sellPrice(_ owned: OwnedGift) -> Int {
        guard let def = GiftCatalog.find(owned.catalogID) else { return 0 }
        if let value = owned.nftValue { return max(1, Int(value / NFTStats.uahPerStar)) }
        return max(1, def.price * 85 / 100)
    }

    @discardableResult
    func sell(_ owned: OwnedGift, owner: Account) -> Int {
        let stars = sellPrice(owned)
        owner.stars += stars
        context.delete(owned)
        try? context.save()
        return stars
    }

    /// Only one worn gift per owner; it shows next to the name in the profile.
    func toggleWorn(_ owned: OwnedGift) {
        let wear = !owned.isWorn
        if wear {
            let ownerID = owned.ownerID
            let all = (try? context.fetch(FetchDescriptor<OwnedGift>(predicate: #Predicate<OwnedGift> { $0.ownerID == ownerID }))) ?? []
            for gift in all where gift.isWorn { gift.isWorn = false }
        }
        owned.isWorn = wear
        try? context.save()
    }

    func toggleHidden(_ owned: OwnedGift) {
        owned.isHidden.toggle()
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
