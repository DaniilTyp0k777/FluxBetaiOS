import SwiftUI
import UIKit
import Lottie

// One mechanism for every collectible gift collection. Each collection is a bundled JSON built
// from cdn.changes.tg/gifts (models/<Gift>/models.json, backdrops/<Gift>/backdrops.json,
// patterns/<Gift>/patterns.json) plus .tgs models, 256 px model PNGs and a pattern atlas.

struct NFTModel: Decodable, Hashable, Identifiable {
    let name: String
    let file: String
    let rarityPermille: Int
    var id: String { name }
}

struct NFTBackdrop: Decodable, Hashable, Identifiable {
    let name: String
    let center: String
    let edge: String
    let pattern: String
    let text: String
    let rarityPermille: Int
    var id: String { name }

    var centerColor: Color { NFTAssets.color(center) }
    var edgeColor: Color { NFTAssets.color(edge) }
    var patternColor: Color { NFTAssets.color(pattern) }
    var textColor: Color { NFTAssets.color(text) }
}

struct NFTAtlas: Decodable, Hashable {
    let file: String
    let cell: Int
    let columns: Int
}

/// A pattern symbol: a cell of its collection's atlas.
struct NFTPattern: Hashable, Identifiable {
    let name: String
    let index: Int
    let rarityPermille: Int
    let atlas: NFTAtlas
    var id: String { name }
}

/// Result of an upgrade: one model, one backdrop, one pattern.
struct NFTLook: Hashable {
    let model: NFTModel
    let backdrop: NFTBackdrop
    let pattern: NFTPattern
}

/// Static configuration of a collection: the shop entry plus where its data lives.
struct NFTCollectionConfig {
    let catalogID: String
    let title: String
    let resource: String
    let price: Int
    let limit: Int
    /// Not published by cdn/api.changes.tg; used for the locally generated "issued" figure.
    let supply: Int
    let tint: UInt32
    let defaultBackdrop: String
    let defaultPattern: String?
}

enum NFTCollections {
    static let configs: [NFTCollectionConfig] = [
        NFTCollectionConfig(catalogID: "gift_limited_pepe", title: "Plush Pepe", resource: "plush_pepe",
                            price: 5000, limit: 100, supply: 2_850, tint: 0x16A34A,
                            defaultBackdrop: "Pacific Green", defaultPattern: "Clover"),
        NFTCollectionConfig(catalogID: "gift_durovs_cap", title: "Durov's Cap", resource: "nft_durovs_cap",
                            price: 25000, limit: 100, supply: 6_100, tint: 0x2563EB,
                            defaultBackdrop: "Midnight Blue", defaultPattern: nil),
        NFTCollectionConfig(catalogID: "gift_precious_peach", title: "Precious Peach", resource: "nft_precious_peach",
                            price: 10000, limit: 150, supply: 3_400, tint: 0xF97316,
                            defaultBackdrop: "Sky Blue", defaultPattern: nil),
        NFTCollectionConfig(catalogID: "gift_heart_locket", title: "Heart Locket", resource: "nft_heart_locket",
                            price: 15000, limit: 100, supply: 1_500, tint: 0xE11D48,
                            defaultBackdrop: "French Violet", defaultPattern: nil),
        NFTCollectionConfig(catalogID: "gift_astral_shard", title: "Astral Shard", resource: "nft_astral_shard",
                            price: 7500, limit: 200, supply: 4_200, tint: 0x7C3AED,
                            defaultBackdrop: "Electric Purple", defaultPattern: nil),
    ]

    private static let lock = NSLock()
    private static var loaded: [String: NFTCollection] = [:]

    static func config(for catalogID: String?) -> NFTCollectionConfig? {
        guard let catalogID else { return nil }
        return configs.first { $0.catalogID == catalogID }
    }

    /// Loads (once) and returns the collection for a gift catalog id. Thread-safe.
    static func collection(for catalogID: String?) -> NFTCollection? {
        guard let config = config(for: catalogID) else { return nil }
        lock.lock()
        defer { lock.unlock() }
        if let cached = loaded[config.catalogID] { return cached }
        let collection = NFTCollection(config: config)
        loaded[config.catalogID] = collection
        return collection
    }

    /// Plush Pepe; used only when an id is unknown so views never have to handle nil.
    static var fallback: NFTCollection { collection(for: configs[0].catalogID)! }
}

final class NFTCollection {
    let config: NFTCollectionConfig
    let giftName: String
    let originalFile: String
    let models: [NFTModel]
    let backdrops: [NFTBackdrop]
    let patterns: [NFTPattern]
    let defaultBackdrop: NFTBackdrop
    let defaultPattern: NFTPattern

    private let warmLock = NSLock()
    private var warmed = false

    private struct RawPattern: Decodable {
        let name: String
        let index: Int
        let rarityPermille: Int
    }

    /// Model PNGs and .tgs files packed into one bundled .bin per collection (offset, length).
    private struct RawPack: Decodable {
        let file: String
        let entries: [String: [Int]]
    }

    private struct RawData: Decodable {
        let gift: String
        let original: String
        let patternAtlas: NFTAtlas
        let models: [NFTModel]
        let backdrops: [NFTBackdrop]
        let patterns: [RawPattern]
        let pack: RawPack?
    }

    init(config: NFTCollectionConfig) {
        self.config = config
        var decoded: RawData?
        if let url = Bundle.main.url(forResource: config.resource, withExtension: "json"),
           let data = try? Data(contentsOf: url) {
            decoded = try? JSONDecoder().decode(RawData.self, from: data)
        }
        if let pack = decoded?.pack {
            NFTAssets.shared.register(packFile: pack.file, entries: pack.entries)
        }
        let atlas = decoded?.patternAtlas ?? NFTAtlas(file: "", cell: 96, columns: 20)
        let loadedBackdrops = decoded?.backdrops ?? []
        let loadedPatterns = (decoded?.patterns ?? []).map {
            NFTPattern(name: $0.name, index: $0.index, rarityPermille: $0.rarityPermille, atlas: atlas)
        }
        giftName = decoded?.gift ?? config.title
        originalFile = decoded?.original ?? ""
        models = decoded?.models ?? []
        backdrops = loadedBackdrops
        patterns = loadedPatterns
        defaultBackdrop = loadedBackdrops.first { $0.name == config.defaultBackdrop } ?? loadedBackdrops.first
            ?? NFTBackdrop(name: "Black", center: "#363738", edge: "#0e0f0f", pattern: "#6c6868",
                           text: "#a9a9a9", rarityPermille: 10)
        defaultPattern = loadedPatterns.first { $0.name == config.defaultPattern } ?? loadedPatterns.first
            ?? NFTPattern(name: "", index: 0, rarityPermille: 0, atlas: atlas)
    }

    // MARK: Lookup and random

    func look(model: String?, backdrop: String?, pattern: String?) -> NFTLook? {
        guard let model, let backdrop, let pattern,
              let m = models.first(where: { $0.name == model }),
              let b = backdrops.first(where: { $0.name == backdrop }),
              let p = patterns.first(where: { $0.name == pattern }) else { return nil }
        return NFTLook(model: m, backdrop: b, pattern: p)
    }

    /// Weighted by rarityPermille from the JSON: rare items drop less often. Equal odds if all are 0.
    static func weighted<T>(_ items: [T], weight: (T) -> Int) -> T? {
        let total = items.reduce(0) { $0 + max(weight($1), 0) }
        guard total > 0 else { return items.randomElement() }
        var roll = Int.random(in: 0..<total)
        for item in items {
            roll -= max(weight(item), 0)
            if roll < 0 { return item }
        }
        return items.last
    }

    func roll() -> NFTLook? {
        guard let m = Self.weighted(models, weight: { $0.rarityPermille }),
              let b = Self.weighted(backdrops, weight: { $0.rarityPermille }),
              let p = Self.weighted(patterns, weight: { $0.rarityPermille }) else { return nil }
        return NFTLook(model: m, backdrop: b, pattern: p)
    }

    /// Roulette filler: uniform, never one of the excluded names (current item and the result).
    func randomModel(excluding names: Set<String>) -> NFTModel? {
        models.filter { !names.contains($0.name) }.randomElement() ?? models.first
    }

    func randomBackdrop(excluding names: Set<String>) -> NFTBackdrop {
        backdrops.filter { !names.contains($0.name) }.randomElement() ?? defaultBackdrop
    }

    func randomPattern(excluding names: Set<String>) -> NFTPattern {
        patterns.filter { !names.contains($0.name) }.randomElement() ?? defaultPattern
    }

    /// Decodes every thumbnail and pattern the roulette can show, once, in the background.
    func prewarmRoulette() {
        warmLock.lock()
        let already = warmed
        warmed = true
        warmLock.unlock()
        guard !already else { return }
        let files = models.map(\.file) + [originalFile]
        let allPatterns = patterns
        DispatchQueue.global(qos: .userInitiated).async {
            for file in files { _ = NFTAssets.shared.thumbnail(file) }
            for pattern in allPatterns { _ = NFTAssets.shared.patternImage(pattern) }
        }
    }
}

/// Decoded, cached artwork shared by all collections (file names are unique per collection prefix).
final class NFTAssets {
    static let shared = NFTAssets()

    private let thumbCache = NSCache<NSString, UIImage>()
    private let patternCache = NSCache<NSString, UIImage>()
    private let animationCache = NSCache<NSString, LottieAnimation>()
    private let atlasLock = NSLock()
    private var atlases: [String: CGImage] = [:]
    private let packLock = NSLock()
    private var packIndex: [String: (pack: String, offset: Int, length: Int)] = [:]
    private var packData: [String: Data] = [:]

    private init() {
        thumbCache.countLimit = 400
        patternCache.countLimit = 1400
        animationCache.countLimit = 16
    }

    func register(packFile: String, entries: [String: [Int]]) {
        packLock.lock()
        defer { packLock.unlock() }
        for (name, range) in entries where range.count == 2 {
            packIndex[name] = (pack: packFile, offset: range[0], length: range[1])
        }
    }

    /// Bytes of `name.ext`: from a memory-mapped collection pack if registered, else a loose bundle file.
    func resourceData(_ name: String, ext: String) -> Data? {
        guard !name.isEmpty else { return nil }
        packLock.lock()
        let entry = packIndex[name + "." + ext]
        var blob: Data?
        if let entry {
            if let cached = packData[entry.pack] {
                blob = cached
            } else if let url = Bundle.main.url(forResource: entry.pack, withExtension: "bin"),
                      let data = try? Data(contentsOf: url, options: .alwaysMapped) {
                packData[entry.pack] = data
                blob = data
            }
        }
        packLock.unlock()
        if let entry, let blob, entry.offset >= 0, entry.offset + entry.length <= blob.count {
            return blob.subdata(in: entry.offset..<(entry.offset + entry.length))
        }
        guard let url = Bundle.main.url(forResource: name, withExtension: ext) else { return nil }
        return try? Data(contentsOf: url)
    }

    /// Display-ready model PNG; safe off the main thread.
    func thumbnail(_ file: String) -> UIImage? {
        let key = file as NSString
        if let cached = thumbCache.object(forKey: key) { return cached }
        guard let data = resourceData(file, ext: "png"), let raw = UIImage(data: data) else { return nil }
        let image = raw.preparingForDisplay() ?? raw
        thumbCache.setObject(image, forKey: key)
        return image
    }

    private func atlasImage(_ file: String) -> CGImage? {
        atlasLock.lock()
        defer { atlasLock.unlock() }
        if let cached = atlases[file] { return cached }
        guard !file.isEmpty, let path = Bundle.main.path(forResource: file, ofType: "png"),
              let raw = UIImage(contentsOfFile: path),
              let image = (raw.preparingForDisplay() ?? raw).cgImage else { return nil }
        atlases[file] = image
        return image
    }

    func patternImage(_ pattern: NFTPattern) -> UIImage? {
        let key = "\(pattern.atlas.file)#\(pattern.index)" as NSString
        if let cached = patternCache.object(forKey: key) { return cached }
        guard let atlas = atlasImage(pattern.atlas.file) else { return nil }
        let cell = pattern.atlas.cell
        let rect = CGRect(x: (pattern.index % pattern.atlas.columns) * cell,
                          y: (pattern.index / pattern.atlas.columns) * cell, width: cell, height: cell)
        guard let cropped = atlas.cropping(to: rect) else { return nil }
        let image = UIImage(cgImage: cropped).withRenderingMode(.alwaysTemplate)
        patternCache.setObject(image, forKey: key)
        return image
    }

    func cachedAnimation(_ file: String) -> LottieAnimation? {
        animationCache.object(forKey: file as NSString)
    }

    /// Decodes a bundled .tgs (gzip + Lottie JSON). Safe to call off the main thread.
    func animation(_ file: String) -> LottieAnimation? {
        if let cached = cachedAnimation(file) { return cached }
        guard let packed = resourceData(file, ext: "tgs"),
              let json = Gzip.decompress(packed),
              let animation = try? LottieAnimation.from(data: json) else { return nil }
        animationCache.setObject(animation, forKey: file as NSString)
        return animation
    }

    /// Decodes a model's Lottie ahead of time (e.g. the rolled result before the reveal).
    func prewarmAnimation(_ file: String) {
        guard cachedAnimation(file) == nil else { return }
        DispatchQueue.global(qos: .userInitiated).async { _ = NFTAssets.shared.animation(file) }
    }

    static func color(_ hex: String) -> Color {
        Color(hex: UInt32(hex.dropFirst(), radix: 16) ?? 0)
    }

    static func rarity(_ permille: Int) -> String {
        let value = Double(permille) / 10
        return value == value.rounded() ? "\(Int(value))%" : String(format: "%.1f%%", value)
    }
}

/// Supply and value are not published by cdn/api.changes.tg, so they are generated locally
/// on upgrade and stored with the gift.
enum NFTStats {
    static let uahPerStar = 0.55

    static func value(for look: NFTLook, basePriceStars: Int) -> Double {
        let base = Double(basePriceStars) * uahPerStar
        let boost = 30.0 / Double(max(look.model.rarityPermille, 1)) * 0.6
            + 20.0 / Double(max(look.backdrop.rarityPermille, 1)) * 0.25
            + 5.0 / Double(max(look.pattern.rarityPermille, 1)) * 0.15
        let value = base * min(boost, 6) * Double.random(in: 0.9...1.15)
        return (value * 100).rounded() / 100
    }

    private static let groupFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = "\u{00A0}"
        f.usesGroupingSeparator = true
        f.maximumFractionDigits = 0
        return f
    }()

    private static let moneyFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = "\u{00A0}"
        f.decimalSeparator = ","
        f.usesGroupingSeparator = true
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f
    }()

    static func grouped(_ value: Int) -> String {
        groupFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    static func uah(_ value: Double) -> String {
        "~" + (moneyFormatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)) + "\u{00A0}₴"
    }
}

extension OwnedGift {
    var collection: NFTCollection { NFTCollections.collection(for: catalogID) ?? NFTCollections.fallback }
    var isNFT: Bool { nftModel != nil }
    var nftLook: NFTLook? { collection.look(model: nftModel, backdrop: nftBackdrop, pattern: nftPattern) }
    /// Transparent model PNG file for this gift (upgraded model or the collection's original).
    var modelFile: String { nftLook?.model.file ?? collection.originalFile }

    var isWorn: Bool {
        get { wornFlag ?? false }
        set { wornFlag = newValue }
    }

    var isHidden: Bool {
        get { hiddenFlag ?? false }
        set { hiddenFlag = newValue }
    }
}
