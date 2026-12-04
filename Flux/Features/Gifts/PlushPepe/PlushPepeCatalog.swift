import SwiftUI
import UIKit
import Lottie

// Data comes from cdn.changes.tg/gifts (models/Plush Pepe/models.json,
// backdrops/Plush Pepe/backdrops.json, patterns/Plush Pepe/patterns.json),
// bundled offline as Resources/PlushPepe/plush_pepe.json.

struct PPModel: Decodable, Hashable, Identifiable {
    let name: String
    let file: String
    let rarityPermille: Int
    var id: String { name }
}

struct PPBackdrop: Decodable, Hashable, Identifiable {
    let name: String
    let center: String
    let edge: String
    let pattern: String
    let text: String
    let rarityPermille: Int
    var id: String { name }

    var centerColor: Color { PlushPepe.color(center) }
    var edgeColor: Color { PlushPepe.color(edge) }
    var patternColor: Color { PlushPepe.color(pattern) }
    var textColor: Color { PlushPepe.color(text) }
}

struct PPPattern: Decodable, Hashable, Identifiable {
    let name: String
    let index: Int
    let rarityPermille: Int
    var id: String { name }
}

struct PPAtlas: Decodable {
    let file: String
    let cell: Int
    let columns: Int
}

private struct PPData: Decodable {
    let gift: String
    let original: String
    let patternAtlas: PPAtlas
    let models: [PPModel]
    let backdrops: [PPBackdrop]
    let patterns: [PPPattern]
}

/// Result of an upgrade: one model, one backdrop, one pattern.
struct NFTLook: Hashable {
    let model: PPModel
    let backdrop: PPBackdrop
    let pattern: PPPattern
}

final class PlushPepe {
    static let shared = PlushPepe()

    let giftName: String
    let originalFile: String
    let models: [PPModel]
    let backdrops: [PPBackdrop]
    let patterns: [PPPattern]
    private let atlas: PPAtlas

    let defaultBackdrop: PPBackdrop
    let defaultPattern: PPPattern

    private let thumbCache = NSCache<NSString, UIImage>()
    private let patternCache = NSCache<NSNumber, UIImage>()
    private let animationCache = NSCache<NSString, LottieAnimation>()
    private let atlasLock = NSLock()
    private var atlasImage: CGImage?
    private var atlasLoaded = false
    private let warmLock = NSLock()
    private var warmed = false

    private init() {
        var decoded: PPData?
        if let url = Bundle.main.url(forResource: "plush_pepe", withExtension: "json"),
           let data = try? Data(contentsOf: url) {
            decoded = try? JSONDecoder().decode(PPData.self, from: data)
        }
        let loadedBackdrops = decoded?.backdrops ?? []
        let loadedPatterns = decoded?.patterns ?? []
        let fallbackBackdrop = PPBackdrop(name: "Pacific Green", center: "#6fc793", edge: "#3b9c84",
                                          pattern: "#006149", text: "#c6fff0", rarityPermille: 10)
        let fallbackPattern = PPPattern(name: "Clover", index: 0, rarityPermille: 0)
        giftName = decoded?.gift ?? "Plush Pepe"
        originalFile = decoded?.original ?? "pp_m_original"
        models = decoded?.models ?? []
        backdrops = loadedBackdrops
        patterns = loadedPatterns
        atlas = decoded?.patternAtlas ?? PPAtlas(file: "pp_patterns_atlas", cell: 96, columns: 20)
        defaultBackdrop = loadedBackdrops.first { $0.name == "Pacific Green" } ?? loadedBackdrops.first ?? fallbackBackdrop
        defaultPattern = loadedPatterns.first { $0.name == "Clover" } ?? loadedPatterns.first ?? fallbackPattern
        thumbCache.countLimit = 120
        patternCache.countLimit = 400
        animationCache.countLimit = 12
    }

    // MARK: Lookup

    func look(model: String?, backdrop: String?, pattern: String?) -> NFTLook? {
        guard let model, let backdrop, let pattern,
              let m = models.first(where: { $0.name == model }),
              let b = backdrops.first(where: { $0.name == backdrop }),
              let p = patterns.first(where: { $0.name == pattern }) else { return nil }
        return NFTLook(model: m, backdrop: b, pattern: p)
    }

    // MARK: Random

    /// Weighted by rarityPermille: rare items (lower permille) drop less often.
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
    func randomModel(excluding names: Set<String>) -> PPModel? {
        models.filter { !names.contains($0.name) }.randomElement() ?? models.first
    }

    func randomBackdrop(excluding names: Set<String>) -> PPBackdrop {
        backdrops.filter { !names.contains($0.name) }.randomElement() ?? defaultBackdrop
    }

    func randomPattern(excluding names: Set<String>) -> PPPattern {
        patterns.filter { !names.contains($0.name) }.randomElement() ?? defaultPattern
    }

    // MARK: Assets

    /// Decoded (display-ready) model thumbnail; safe off the main thread.
    func thumbnail(_ file: String) -> UIImage? {
        let key = file as NSString
        if let cached = thumbCache.object(forKey: key) { return cached }
        guard let path = Bundle.main.path(forResource: file, ofType: "png"),
              let raw = UIImage(contentsOfFile: path) else { return nil }
        let image = raw.preparingForDisplay() ?? raw
        thumbCache.setObject(image, forKey: key)
        return image
    }

    private func loadAtlas() -> CGImage? {
        atlasLock.lock()
        defer { atlasLock.unlock() }
        if !atlasLoaded {
            atlasLoaded = true
            if let path = Bundle.main.path(forResource: atlas.file, ofType: "png"),
               let raw = UIImage(contentsOfFile: path) {
                atlasImage = (raw.preparingForDisplay() ?? raw).cgImage
            }
        }
        return atlasImage
    }

    func patternImage(_ pattern: PPPattern) -> UIImage? {
        let key = NSNumber(value: pattern.index)
        if let cached = patternCache.object(forKey: key) { return cached }
        guard let atlasImage = loadAtlas() else { return nil }
        let cell = atlas.cell
        let rect = CGRect(x: (pattern.index % atlas.columns) * cell, y: (pattern.index / atlas.columns) * cell,
                          width: cell, height: cell)
        guard let cropped = atlasImage.cropping(to: rect) else { return nil }
        let image = UIImage(cgImage: cropped).withRenderingMode(.alwaysTemplate)
        patternCache.setObject(image, forKey: key)
        return image
    }

    /// Decodes every thumbnail and pattern the roulette can show, once, in the background.
    func prewarmRoulette() {
        warmLock.lock()
        let already = warmed
        warmed = true
        warmLock.unlock()
        guard !already else { return }
        let modelFiles = models.map(\.file) + [originalFile]
        let allPatterns = patterns
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            for file in modelFiles { _ = thumbnail(file) }
            for pattern in allPatterns { _ = patternImage(pattern) }
        }
    }

    /// Decodes a model's Lottie ahead of time (e.g. the rolled result before the reveal).
    func prewarmAnimation(_ file: String) {
        guard cachedAnimation(file) == nil else { return }
        DispatchQueue.global(qos: .userInitiated).async { [self] in _ = animation(file) }
    }

    func cachedAnimation(_ file: String) -> LottieAnimation? {
        animationCache.object(forKey: file as NSString)
    }

    /// Decodes a bundled .tgs (gzip + Lottie JSON). Safe to call off the main thread.
    func animation(_ file: String) -> LottieAnimation? {
        if let cached = cachedAnimation(file) { return cached }
        guard let url = Bundle.main.url(forResource: file, withExtension: "tgs"),
              let packed = try? Data(contentsOf: url),
              let json = Gzip.decompress(packed),
              let animation = try? LottieAnimation.from(data: json) else { return nil }
        animationCache.setObject(animation, forKey: file as NSString)
        return animation
    }

    // MARK: Helpers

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
    static let supply = 2_850
    static let uahPerStar = 0.55

    static func value(for look: NFTLook, basePriceStars: Int) -> Double {
        let base = Double(basePriceStars) * uahPerStar
        let boost = 30.0 / Double(max(look.model.rarityPermille, 1)) * 0.6
            + 20.0 / Double(max(look.backdrop.rarityPermille, 1)) * 0.25
            + 5.0 / Double(max(look.pattern.rarityPermille, 1)) * 0.15
        let value = base * boost * Double.random(in: 0.9...1.15)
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
    var isNFT: Bool { nftModel != nil }
    var nftLook: NFTLook? { PlushPepe.shared.look(model: nftModel, backdrop: nftBackdrop, pattern: nftPattern) }

    var isWorn: Bool {
        get { wornFlag ?? false }
        set { wornFlag = newValue }
    }

    var isHidden: Bool {
        get { hiddenFlag ?? false }
        set { hiddenFlag = newValue }
    }
}
