import SwiftUI
import UIKit
import Lottie

/// Radial backdrop like Telegram's unique gifts: centerColor in the middle, edgeColor outside.
struct NFTBackdropView: View {
    let backdrop: PPBackdrop

    var body: some View {
        GeometryReader { geo in
            RadialGradient(colors: [backdrop.centerColor, backdrop.edgeColor], center: .center,
                           startRadius: 0, endRadius: max(geo.size.width, geo.size.height) * 0.62)
        }
    }
}

/// Pattern symbols on rings around the model, tinted with the backdrop's patternColor.
struct NFTPatternView: View {
    let pattern: PPPattern
    let color: Color

    private struct Ring {
        let radius: CGFloat
        let count: Int
        let size: CGFloat
        let alpha: Double
        let phase: Double
    }

    private static let rings: [Ring] = [
        Ring(radius: 0.36, count: 8, size: 0.085, alpha: 0.55, phase: 0.39),
        Ring(radius: 0.48, count: 12, size: 0.07, alpha: 0.4, phase: 0),
        Ring(radius: 0.60, count: 16, size: 0.06, alpha: 0.28, phase: 0.2),
        Ring(radius: 0.74, count: 20, size: 0.05, alpha: 0.18, phase: 0),
    ]

    var body: some View {
        let image = PlushPepe.shared.patternImage(pattern)
        Canvas { ctx, size in
            guard let image else { return }
            var symbol = ctx.resolve(Image(uiImage: image).renderingMode(.template))
            symbol.shading = .color(color)
            let side = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            for ring in Self.rings {
                let d = ring.size * side
                for i in 0..<ring.count {
                    let angle = Double(i) / Double(ring.count) * 2 * .pi + ring.phase
                    let x = center.x + CGFloat(cos(angle)) * ring.radius * side
                    let y = center.y + CGFloat(sin(angle)) * ring.radius * side
                    var layer = ctx
                    layer.opacity = ring.alpha
                    layer.draw(symbol, in: CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// Model artwork: a static thumbnail, replaced by the Lottie animation once it is decoded.
struct NFTModelLayer: View {
    let file: String
    let animated: Bool
    @State private var ready = false

    var body: some View {
        ZStack {
            if let image = PlushPepe.shared.thumbnail(file) {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .opacity(animated && ready ? 0 : 1)
            }
            if animated {
                LottieModelView(file: file) { ready = true }
            }
        }
    }
}

/// Backdrop + pattern + model. Each layer is keyed so roulette changes cross-fade.
struct NFTHero: View {
    let modelFile: String
    let backdrop: PPBackdrop
    let pattern: PPPattern
    var animateModel: Bool = true
    var modelScale: CGFloat = 0.56
    var modelOffset: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                NFTBackdropView(backdrop: backdrop)
                    .id("bd-" + backdrop.name)
                    .transition(.opacity)
                NFTPatternView(pattern: pattern, color: backdrop.patternColor)
                    .id("pt-" + pattern.name + "-" + backdrop.name)
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
                NFTModelLayer(file: modelFile, animated: animateModel)
                    .frame(width: side * modelScale, height: side * modelScale)
                    .offset(y: modelOffset)
                    .id("m-" + modelFile)
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.55).combined(with: .opacity),
                        removal: .scale(scale: 1.18).combined(with: .opacity)))
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

/// Square gift tile used in the shop, grids, chat bubbles and the profile orbit.
struct NFTGiftArtwork: View {
    let modelFile: String
    let backdrop: PPBackdrop
    let pattern: PPPattern
    let size: CGFloat
    var animated: Bool = false

    var body: some View {
        NFTHero(modelFile: modelFile, backdrop: backdrop, pattern: pattern,
                animateModel: animated, modelScale: 0.68)
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
    }
}

// MARK: - Lottie

/// Plays a bundled .tgs model. Decoding happens off the main thread and is cached.
struct LottieModelView: UIViewRepresentable {
    let file: String
    var onReady: (() -> Void)? = nil

    func makeUIView(context: Context) -> LottieHostView {
        LottieHostView(frame: .zero)
    }

    func updateUIView(_ view: LottieHostView, context: Context) {
        view.onReady = onReady
        view.load(file)
    }
}

final class LottieHostView: UIView {
    private let animationView = LottieAnimationView()
    private var file: String?
    var onReady: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false
        animationView.contentMode = .scaleAspectFit
        animationView.backgroundBehavior = .pauseAndRestore
        animationView.loopMode = .loop
        animationView.translatesAutoresizingMaskIntoConstraints = false
        animationView.setContentHuggingPriority(.defaultLow, for: .horizontal)
        animationView.setContentHuggingPriority(.defaultLow, for: .vertical)
        animationView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        animationView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        addSubview(animationView)
        NSLayoutConstraint.activate([
            animationView.leadingAnchor.constraint(equalTo: leadingAnchor),
            animationView.trailingAnchor.constraint(equalTo: trailingAnchor),
            animationView.topAnchor.constraint(equalTo: topAnchor),
            animationView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func load(_ name: String) {
        guard name != file else { return }
        file = name
        if let cached = PlushPepe.shared.cachedAnimation(name) {
            show(cached)
            return
        }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let animation = PlushPepe.shared.animation(name)
            DispatchQueue.main.async {
                guard let self, self.file == name, let animation else { return }
                self.show(animation)
            }
        }
    }

    private func show(_ animation: LottieAnimation) {
        animationView.animation = animation
        animationView.play()
        let callback = onReady
        DispatchQueue.main.async { callback?() }
    }
}

// MARK: - Slot-machine text

/// Old value slides up and out, new value slides in from below (driven by withAnimation).
struct SlotValue: View {
    let key: String
    let title: String
    var rarity: String? = nil
    var muted: Bool = false
    @Environment(\.palette) private var p

    var body: some View {
        ZStack(alignment: .trailing) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.roboto(15, .medium))
                    .foregroundStyle(muted ? p.muted : p.text)
                    .lineLimit(1)
                if let rarity {
                    Text(rarity)
                        .font(.roboto(11, .medium))
                        .foregroundStyle(p.accent)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(p.accent.opacity(0.16), in: Capsule())
                }
            }
            .id(key)
            .transition(.asymmetric(
                insertion: .move(edge: .bottom).combined(with: .opacity),
                removal: .move(edge: .top).combined(with: .opacity)))
        }
        .frame(maxWidth: .infinity, minHeight: 26, maxHeight: 26, alignment: .trailing)
        .clipped()
    }
}

struct NFTInfoItem: Identifiable {
    let id: String
    let label: String
    let key: String
    let value: String
    var rarity: String? = nil
    var muted: Bool = false
}

/// Owner / Model / Backdrop / Symbol / Value table from Telegram's unique gift card.
struct NFTInfoTable: View {
    let items: [NFTInfoItem]
    @Environment(\.palette) private var p

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                HStack(spacing: 12) {
                    Text(item.label)
                        .font(.roboto(14))
                        .foregroundStyle(p.muted)
                        .frame(width: 96, alignment: .leading)
                    SlotValue(key: item.key, title: item.value, rarity: item.rarity, muted: item.muted)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                if index < items.count - 1 {
                    Rectangle().fill(p.border.opacity(0.7)).frame(height: 0.5).padding(.leading, 14)
                }
            }
        }
        .background(p.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous).stroke(p.border, lineWidth: 1))
    }
}

// MARK: - Confetti

/// Confetti burst that flies up from the bottom edge and falls back under gravity.
struct ConfettiView: View {
    let trigger: Int
    let colors: [Color]

    private struct Particle {
        let x: CGFloat
        let vx: CGFloat
        let vy: CGFloat
        let size: CGFloat
        let angle: Double
        let spin: Double
        let flutter: Double
        let color: Int
        let delay: Double
    }

    @State private var start: Date?
    @State private var particles: [Particle] = []
    private let duration: Double = 3.4

    var body: some View {
        TimelineView(.animation(paused: start == nil)) { timeline in
            Canvas { ctx, size in
                guard let start, !colors.isEmpty else { return }
                let elapsed = timeline.date.timeIntervalSince(start)
                let gravity = size.height * 1.6
                for p in particles {
                    let t = elapsed - p.delay
                    guard t > 0 else { continue }
                    let x = p.x * size.width + p.vx * size.width * CGFloat(t)
                    let y = size.height + 16 - p.vy * size.height * CGFloat(t) + 0.5 * gravity * CGFloat(t * t)
                    let alpha = max(0, min(1, (duration - elapsed) / 0.7))
                    guard alpha > 0 else { continue }
                    var layer = ctx
                    layer.opacity = alpha
                    layer.translateBy(x: x, y: y)
                    layer.rotate(by: .radians(p.angle + p.spin * t))
                    let w = p.size
                    let h = p.size * 0.5 * CGFloat(abs(cos(p.flutter * t)) * 0.8 + 0.2)
                    layer.fill(Path(roundedRect: CGRect(x: -w / 2, y: -h / 2, width: w, height: h), cornerRadius: 1.5),
                               with: .color(colors[p.color % colors.count]))
                }
            }
        }
        .allowsHitTesting(false)
        .onChange(of: trigger) { _, _ in fire() }
    }

    private func fire() {
        particles = (0..<150).map { _ in
            Particle(x: .random(in: 0.05...0.95),
                     vx: .random(in: -0.25...0.25),
                     vy: .random(in: 1.35...1.95),
                     size: .random(in: 7...12),
                     angle: .random(in: 0...(2 * .pi)),
                     spin: .random(in: -9...9),
                     flutter: .random(in: 4...11),
                     color: Int.random(in: 0..<64),
                     delay: .random(in: 0...0.25))
        }
        start = Date()
        DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.1) { start = nil }
    }
}

// MARK: - Haptics

/// One light tick per roulette step (stronger as it slows), a rigid thud when a stage stops.
@MainActor
final class RouletteFeedback {
    private let tickGenerator = UIImpactFeedbackGenerator(style: .light)
    private let stopGenerator = UIImpactFeedbackGenerator(style: .rigid)

    func prepare() {
        tickGenerator.prepare()
        stopGenerator.prepare()
    }

    func tick(_ progress: Double) {
        guard Haptics.enabled else { return }
        tickGenerator.impactOccurred(intensity: CGFloat(0.45 + 0.5 * min(max(progress, 0), 1)))
        tickGenerator.prepare()
    }

    func stop() {
        guard Haptics.enabled else { return }
        stopGenerator.impactOccurred(intensity: 1)
        stopGenerator.prepare()
    }
}
