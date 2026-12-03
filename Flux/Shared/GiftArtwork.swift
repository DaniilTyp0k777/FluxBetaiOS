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

/// tg-pinned-gift-float: pinned gifts orbit and float around the profile avatar.
struct PinnedGiftOrbit: View {
    let gifts: [OwnedGift]
    let radius: CGFloat
    @State private var floating = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            ForEach(Array(gifts.prefix(6).enumerated()), id: \.element.id) { index, owned in
                if let def = GiftCatalog.find(owned.catalogID) {
                    let angle = Angle.degrees(Double(index) / Double(max(gifts.prefix(6).count, 1)) * 360 - 90)
                    GiftArtwork(gift: def, variant: owned.variant, nft: owned.nftLook, size: 30)
                        .offset(x: cos(angle.radians) * radius, y: sin(angle.radians) * radius)
                        .offset(y: floating ? -4 : 4)
                        .animation(
                            reduceMotion ? nil :
                                .easeInOut(duration: 2.4).repeatForever(autoreverses: true).delay(Double(index) * 0.25),
                            value: floating)
                }
            }
        }
        .onAppear { floating = true }
        .allowsHitTesting(false)
    }
}
