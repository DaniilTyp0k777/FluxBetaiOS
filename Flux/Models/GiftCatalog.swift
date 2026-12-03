import Foundation

/// Gift list from settings.js. Regular gifts use SF Symbols, limited ones use the bundled PNGs.
struct GiftDefinition: Identifiable, Hashable {
    let id: String
    let title: String
    let price: Int
    let limit: Int?
    let symbol: String?
    let imageName: String?
    let variants: [String]
    let tint: UInt32

    var isLimited: Bool { limit != nil }
    var isUpgradable: Bool { !variants.isEmpty }
}

enum GiftCatalog {
    static let upgradePrice = 250

    static let all: [GiftDefinition] = [
        .init(id: "gift_heart", title: "Сердце", price: 15, limit: nil, symbol: "heart.fill", imageName: nil, variants: [], tint: 0xEF4444),
        .init(id: "gift_bear", title: "Мишка", price: 15, limit: nil, symbol: "teddybear.fill", imageName: nil, variants: [], tint: 0xB45309),
        .init(id: "gift_box", title: "Подарок", price: 25, limit: nil, symbol: "gift.fill", imageName: nil, variants: [], tint: 0x3B82F6),
        .init(id: "gift_rose", title: "Роза", price: 25, limit: nil, symbol: "camera.macro", imageName: nil, variants: [], tint: 0xE11D48),
        .init(id: "gift_cake", title: "Торт", price: 50, limit: nil, symbol: "birthday.cake.fill", imageName: nil, variants: [], tint: 0xF472B6),
        .init(id: "gift_flowers", title: "Букет", price: 50, limit: nil, symbol: "leaf.fill", imageName: nil, variants: [], tint: 0x22C55E),
        .init(id: "gift_rocket", title: "Ракета", price: 50, limit: nil, symbol: "paperplane.fill", imageName: nil, variants: [], tint: 0x8B5CF6),
        .init(id: "gift_trophy", title: "Кубок", price: 100, limit: nil, symbol: "trophy.fill", imageName: nil, variants: [], tint: 0xF59E0B),
        .init(id: "gift_ring", title: "Кольцо", price: 100, limit: nil, symbol: "seal.fill", imageName: nil, variants: [], tint: 0x38BDF8),
        .init(id: "gift_limited_sunglasses", title: "Очки", price: 30000, limit: 100, symbol: "sunglasses.fill", imageName: nil, variants: [], tint: 0x0F172A),
        .init(id: "gift_limited_redo", title: "Redo", price: 25000, limit: 2500, symbol: nil, imageName: "gift_limited_redo",
              variants: ["gift_limited_redo_astronaut", "gift_limited_redo_bee", "gift_limited_redo_devil",
                         "gift_limited_redo_gold", "gift_limited_redo_greece", "gift_limited_redo_hacker",
                         "gift_limited_redo_home", "gift_limited_redo_hourse", "gift_limited_redo_mumi"], tint: 0x7C3AED),
        .init(id: "gift_limited_pepe", title: "Pepe", price: 5000, limit: 100, symbol: nil, imageName: "gift_limited_pepe",
              variants: ["gift_limited_pepe_ghost", "gift_limited_pepe_golden", "gift_limited_pepe_ninja",
                         "gift_limited_pepe_pumpkin"], tint: 0x16A34A),
    ]

    static func find(_ id: String?) -> GiftDefinition? {
        guard let id else { return nil }
        return all.first { $0.id == id }
    }
}
