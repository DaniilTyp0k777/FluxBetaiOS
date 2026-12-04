import Foundation
import SwiftData

/// The shop sells only real collectible gifts from cdn.changes.tg; each entry comes from
/// `NFTCollections.configs`. The hand-made gifts of the web version were removed
/// (see GiftMigration for what happens to ones already stored on a device).
struct GiftDefinition: Identifiable, Hashable {
    let id: String
    let title: String
    let price: Int
    let limit: Int?
    let tint: UInt32

    var isLimited: Bool { limit != nil }
    var isUpgradable: Bool { true }
    var nft: Bool { true }
}

enum GiftCatalog {
    static let upgradePrice = 250

    static let all: [GiftDefinition] = NFTCollections.configs.map {
        GiftDefinition(id: $0.catalogID, title: $0.title, price: $0.price, limit: $0.limit, tint: $0.tint)
    }

    static func find(_ id: String?) -> GiftDefinition? {
        guard let id else { return nil }
        return all.first { $0.id == id }
    }
}

/// Moves gifts and gift messages that point at removed hand-made gifts onto a similar real
/// collection, so old local databases keep working. Runs once per launch; cheap when clean.
@MainActor
enum GiftMigration {
    static let replacements: [String: String] = [
        "gift_heart": "gift_heart_locket",
        "gift_ring": "gift_heart_locket",
        "gift_rose": "gift_precious_peach",
        "gift_flowers": "gift_precious_peach",
        "gift_cake": "gift_precious_peach",
        "gift_bear": "gift_precious_peach",
        "gift_box": "gift_precious_peach",
        "gift_rocket": "gift_astral_shard",
        "gift_limited_redo": "gift_astral_shard",
        "gift_trophy": "gift_durovs_cap",
        "gift_limited_sunglasses": "gift_durovs_cap",
    ]

    static func replacement(for id: String) -> String {
        replacements[id] ?? "gift_precious_peach"
    }

    static func run(context: ModelContext) {
        let known = Set(GiftCatalog.all.map(\.id))
        var changed = false
        let gifts = (try? context.fetch(FetchDescriptor<OwnedGift>())) ?? []
        for gift in gifts {
            if !known.contains(gift.catalogID) {
                gift.catalogID = replacement(for: gift.catalogID)
                gift.variant = nil
                gift.nftModel = nil
                gift.nftBackdrop = nil
                gift.nftPattern = nil
                gift.nftNumber = nil
                changed = true
            } else if gift.variant != nil {
                // Old PNG variants (pepe/redo art) are gone; the gift stays and can be upgraded.
                gift.variant = nil
                changed = true
            }
        }
        let messages = (try? context.fetch(FetchDescriptor<Message>())) ?? []
        for message in messages {
            if let id = message.giftCatalogID, !known.contains(id) {
                message.giftCatalogID = replacement(for: id)
                changed = true
            }
        }
        if changed { try? context.save() }
    }
}
