import SwiftUI
import UIKit

/// Renders a catalog gift. Default: a static tile pre-rendered off the main thread and cached.
/// `animated: true` (send sheet, collection page) uses the live hero with the Lottie model.
struct GiftArtwork: View {
    let gift: GiftDefinition
    var nft: NFTLook? = nil
    var size: CGFloat = 64
    var animated: Bool = false

    var body: some View {
        let collection = NFTCollections.collection(for: gift.id) ?? NFTCollections.fallback
        let modelFile = nft?.model.file ?? collection.originalFile
        let backdrop = nft?.backdrop ?? collection.defaultBackdrop
        let pattern = nft?.pattern ?? collection.defaultPattern
        if animated {
            NFTGiftArtwork(modelFile: modelFile, backdrop: backdrop, pattern: pattern, size: size, animated: true)
        } else {
            NFTPreviewTile(modelFile: modelFile, backdrop: backdrop, pattern: pattern, size: size)
        }
    }
}

/// Transparent model for the profile orbit: downsampled PNG only, no backdrop or disc.
struct OrbitGiftImage: View {
    let owned: OwnedGift
    let size: CGFloat

    var body: some View {
        NFTThumbImage(file: owned.modelFile, size: size)
    }
}

/// Gifts on fixed, equally spaced slots around the avatar. All slots rotate together at one speed,
/// so the distance between neighbours never changes; each gift only bobs a little (less than half
/// the gap). The lower arc (name, username, buttons) is excluded: a gift passing there shrinks,
/// fades and slips behind the avatar. At most `maxSlots` gifts are shown; the rest stay in the grid.
struct GiftOrbitView: View {
    let gifts: [OwnedGift]
    let avatarSize: CGFloat
    var giftSize: CGFloat = 34
    var maxSlots: Int = 8
    var paused: Bool = false
    var onTap: (OwnedGift) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let speed = 2 * Double.pi / 60

    private struct Placement {
        let point: CGPoint
        let scale: CGFloat
        let opacity: Double
        let tilt: Double
        let sparkle: Double
    }

    private static func smoothstep(_ a: Double, _ b: Double, _ v: Double) -> Double {
        let x = min(max((v - a) / (b - a), 0), 1)
        return x * x * (3 - 2 * x)
    }

    private func place(index: Int, count: Int, t: Double, center c: CGPoint) -> Placement {
        let r0 = avatarSize / 2
        let ring = r0 + giftSize * 0.5 + 18
        let step = 2 * Double.pi / Double(max(count, 1))
        let theta = -Double.pi / 2 + Double(index) * step + Self.speed * t
        let down = sin(theta) // +1 is straight below the avatar (screen y grows downward)
        let dive = Self.smoothstep(0.3, 0.72, down)
        let r = ring * CGFloat(1 - dive) + r0 * 0.35 * CGFloat(dive)
        let chord = count > 1 ? 2 * Double(ring) * sin(step / 2) : Double(ring) * 2
        let gap = max(chord - Double(giftSize), 0)
        let amplitude = min(3, gap * 0.4)
        let phase = Double(index) * 1.7
        let bob = sin(t * 1.3 + phase) * amplitude * (1 - dive)
        return Placement(point: CGPoint(x: c.x + CGFloat(cos(theta)) * r,
                                        y: c.y + CGFloat(down) * r * 0.86 + CGFloat(bob)),
                         scale: CGFloat(1 - 0.4 * dive),
                         opacity: 1 - dive,
                         tilt: sin(t * 0.8 + phase) * 6,
                         sparkle: 0.5 + 0.5 * sin(t * 2.4 + phase))
    }

    var body: some View {
        let items = Array(gifts.prefix(maxSlots))
        GeometryReader { geo in
            let c = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            TimelineView(.animation(minimumInterval: nil, paused: reduceMotion || paused || items.isEmpty)) { timeline in
                let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
                ZStack {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, owned in
                        let pl = place(index: index, count: items.count, t: t, center: c)
                        ZStack(alignment: .topTrailing) {
                            OrbitGiftImage(owned: owned, size: giftSize)
                                .rotationEffect(.degrees(pl.tilt))
                            Image(systemName: "sparkle")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(Tokens.Brand.gold)
                                .opacity(pl.sparkle * 0.85)
                                .offset(x: 4, y: -2)
                        }
                        .frame(width: giftSize + 10, height: giftSize + 10)
                        .contentShape(Rectangle())
                        .scaleEffect(pl.scale)
                        .opacity(pl.opacity)
                        .position(pl.point)
                        .allowsHitTesting(pl.opacity > 0.6)
                        .onTapGesture {
                            Haptics.selection()
                            onTap(owned)
                        }
                    }
                }
            }
        }
    }
}
