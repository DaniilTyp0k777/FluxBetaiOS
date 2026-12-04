import SwiftUI
import UIKit

/// Renders a catalog gift: bundled PNG for limited gifts, SF Symbol on a tinted disc otherwise.
struct GiftArtwork: View {
    let gift: GiftDefinition
    var variant: String? = nil
    var nft: NFTLook? = nil
    var size: CGFloat = 64

    var body: some View {
        if gift.nft {
            let catalog = PlushPepe.shared
            NFTGiftArtwork(modelFile: nft?.model.file ?? catalog.originalFile,
                           backdrop: nft?.backdrop ?? catalog.defaultBackdrop,
                           pattern: nft?.pattern ?? catalog.defaultPattern,
                           size: size, animated: size >= 90)
        } else if let name = variant ?? gift.imageName, let img = UIImage(named: name) {
            Image(uiImage: img)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
        } else {
            ZStack {
                Circle().fill(Color(hex: gift.tint).opacity(0.18))
                Image(systemName: gift.symbol ?? "gift.fill")
                    .font(.system(size: size * 0.46, weight: .semibold))
                    .foregroundStyle(Color(hex: gift.tint == 0x0F172A ? 0xFACC15 : gift.tint))
            }
            .frame(width: size, height: size)
        }
    }
}

/// Transparent render of a gift for the profile orbit: the model PNG only, no backdrop or disc.
struct OrbitGiftImage: View {
    let owned: OwnedGift
    let size: CGFloat

    var body: some View {
        if let def = GiftCatalog.find(owned.catalogID) {
            if def.nft {
                if let image = PlushPepe.shared.thumbnail(owned.nftLook?.model.file ?? PlushPepe.shared.originalFile) {
                    Image(uiImage: image)
                        .resizable()
                        .interpolation(.medium)
                        .scaledToFit()
                        .frame(width: size, height: size)
                }
            } else if let name = owned.variant ?? def.imageName, let image = UIImage(named: name) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size)
            } else {
                Image(systemName: def.symbol ?? "gift.fill")
                    .font(.system(size: size * 0.7, weight: .semibold))
                    .foregroundStyle(Color(hex: def.tint == 0x0F172A ? 0xFACC15 : def.tint))
                    .frame(width: size, height: size)
            }
        }
    }
}

/// Gifts drifting on an orbit around the profile avatar, each with its own phase, speed and bob.
/// The lower arc (where the name and buttons are) is excluded: there a gift shrinks, fades and
/// slips behind the avatar, then comes out on the other side. Driven by TimelineView; only a
/// handful of positioned images are updated per frame.
struct GiftOrbitView: View {
    let gifts: [OwnedGift]
    let avatarSize: CGFloat
    var giftSize: CGFloat = 34
    var onTap: (OwnedGift) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Orbit {
        let phase: Double
        let speed: Double
        let radius: CGFloat
        let bobSpeed: Double
        let bobPhase: Double
        let tiltSpeed: Double
    }

    private struct Placement {
        let point: CGPoint
        let scale: CGFloat
        let opacity: Double
        let tilt: Double
        let sparkle: Double
    }

    private func orbit(_ index: Int, count: Int) -> Orbit {
        let seed = Double(index) * 1.618 + 0.4
        return Orbit(phase: -Double.pi / 2 + Double(index) / Double(max(count, 1)) * 2 * Double.pi,
                     speed: 2 * Double.pi / 48 * (1 + 0.07 * sin(seed * 3.1)),
                     radius: CGFloat(8 * sin(seed * 2.3)),
                     bobSpeed: 1.1 + 0.35 * cos(seed),
                     bobPhase: seed * 2,
                     tiltSpeed: 0.7 + 0.3 * sin(seed * 1.7))
    }

    private static func smoothstep(_ a: Double, _ b: Double, _ v: Double) -> Double {
        let x = min(max((v - a) / (b - a), 0), 1)
        return x * x * (3 - 2 * x)
    }

    private func place(_ o: Orbit, t: Double, center c: CGPoint) -> Placement {
        let r0 = avatarSize / 2
        let ring = r0 + giftSize * 0.5 + 18 + o.radius
        let theta = o.phase + o.speed * t
        let down = sin(theta) // +1 is straight below the avatar (screen y grows downward)
        let dive = Self.smoothstep(0.3, 0.72, down)
        let r = ring * CGFloat(1 - dive) + r0 * 0.35 * CGFloat(dive)
        let bob = sin(t * o.bobSpeed + o.bobPhase) * 4 * (1 - dive)
        let x = c.x + CGFloat(cos(theta)) * r
        let y = c.y + CGFloat(down) * r * 0.86 + CGFloat(bob)
        return Placement(point: CGPoint(x: x, y: y),
                         scale: CGFloat(1 - 0.4 * dive),
                         opacity: 1 - dive,
                         tilt: sin(t * o.tiltSpeed + o.bobPhase) * 9,
                         sparkle: 0.5 + 0.5 * sin(t * 2.4 + o.bobPhase * 1.3))
    }

    var body: some View {
        let items = Array(gifts.prefix(6))
        GeometryReader { geo in
            let c = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            TimelineView(.animation(minimumInterval: nil, paused: reduceMotion || items.isEmpty)) { timeline in
                let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
                ZStack {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, owned in
                        let pl = place(orbit(index, count: items.count), t: t, center: c)
                        ZStack(alignment: .topTrailing) {
                            OrbitGiftImage(owned: owned, size: giftSize)
                                .rotationEffect(.degrees(pl.tilt))
                            Image(systemName: "sparkle")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(Tokens.Brand.gold)
                                .opacity(pl.sparkle * 0.9)
                                .offset(x: 4, y: -2)
                        }
                        .frame(width: giftSize + 12, height: giftSize + 12)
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
