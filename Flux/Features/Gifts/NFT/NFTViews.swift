import SwiftUI
import UIKit
import Lottie

/// Radial backdrop like Telegram's unique gifts: centerColor in the middle, edgeColor outside.
struct NFTBackdropView: View {
    let backdrop: NFTBackdrop
    var center: UnitPoint = .center

    var body: some View {
        GeometryReader { geo in
            RadialGradient(colors: [backdrop.centerColor, backdrop.edgeColor], center: center,
                           startRadius: 0, endRadius: max(geo.size.width, geo.size.height) * 0.7)
        }
    }
}

/// Pattern symbols repeated on rings around the model, tinted with the backdrop's patternColor.
struct NFTPatternView: View {
    let pattern: NFTPattern
    let color: Color
    var centerOffset: CGFloat = 0

    var body: some View {
        let image = NFTAssets.shared.patternImage(pattern)
        Canvas { ctx, size in
            guard let image else { return }
            var symbol = ctx.resolve(Image(uiImage: image).renderingMode(.template))
            symbol.shading = .color(color)
            let side = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: size.height / 2 + centerOffset)
            for ring in NFTPatternLayout.rings {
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

/// Model artwork: a pre-decoded thumbnail, cross-faded to the Lottie animation once it plays.
struct NFTModelLayer: View {
    let file: String
    let animated: Bool
    @State private var ready = false

    var body: some View {
        ZStack {
            if let image = NFTAssets.shared.thumbnail(file) {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.medium)
                    .scaledToFit()
                    .opacity(animated && ready ? 0 : 1)
            }
            if animated {
                LottieModelView(file: file) {
                    withAnimation(.easeOut(duration: 0.2)) { ready = true }
                }
            }
        }
    }
}

/// Backdrop + pattern + model. Every layer changes in place by cross-fading; the model keeps one
/// size and position. `modelSize` / `modelCenterY` (points from the top) pin the model exactly;
/// `plain` hides backdrop and pattern (a gift that is not upgraded yet).
struct NFTHero: View {
    let modelFile: String
    let backdrop: NFTBackdrop
    let pattern: NFTPattern
    var animateModel: Bool = true
    var modelScale: CGFloat = 0.56
    /// Vertical offset of the model (and the pattern rings / gradient center) from the middle.
    var centerOffset: CGFloat = 0
    var modelSize: CGFloat? = nil
    var modelCenterY: CGFloat? = nil
    var plain: Bool = false
    var plainColor: Color = .clear

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let modelSide = modelSize ?? side * modelScale
            let offset = modelCenterY.map { $0 - geo.size.height / 2 } ?? centerOffset
            let unitY = 0.5 + offset / max(geo.size.height, 1)
            ZStack {
                if plain {
                    Rectangle().fill(plainColor)
                        .transition(.opacity)
                } else {
                    NFTBackdropView(backdrop: backdrop, center: UnitPoint(x: 0.5, y: unitY))
                        .id("bd-" + backdrop.name)
                        .transition(.opacity)
                    NFTPatternView(pattern: pattern, color: backdrop.patternColor, centerOffset: offset)
                        .id("pt-" + pattern.name + "-" + backdrop.name)
                        .transition(.opacity)
                }
                ZStack {
                    NFTModelLayer(file: modelFile, animated: animateModel)
                        .frame(width: modelSide, height: modelSide)
                        .id("m-" + modelFile)
                        .transition(.opacity)
                }
                .frame(width: modelSide, height: modelSide)
                .offset(y: offset)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

/// Square gift tile used in the shop, grids and chat bubbles.
struct NFTGiftArtwork: View {
    let modelFile: String
    let backdrop: NFTBackdrop
    let pattern: NFTPattern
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
        if let cached = NFTAssets.shared.cachedAnimation(name) {
            show(cached)
            return
        }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let animation = NFTAssets.shared.animation(name)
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

// MARK: - Slot text

/// Drum value: the new text rolls in from the top while the old one rolls out downward, inside a
/// mask exactly one line high, so two words are never visible on top of each other and the row
/// height never changes. The rarity badge has a fixed width and only fades in once the value stops.
struct SlotValue: View {
    let key: String
    let title: String
    var rarity: String? = nil
    var showsRarity: Bool = true
    var muted: Bool = false
    var color: Color? = nil
    var font: Font = .roboto(15, .medium)
    var alignment: Alignment = .leading
    var height: CGFloat = 26
    @Environment(\.palette) private var p

    var body: some View {
        HStack(spacing: 6) {
            ZStack(alignment: alignment) {
                Text(title)
                    .font(font)
                    .foregroundStyle(color ?? (muted ? p.muted : p.text))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: alignment)
                    .id(key)
                    .transition(.asymmetric(insertion: .offset(y: -height), removal: .offset(y: height)))
            }
            .frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: alignment)
            .clipped()
            if let rarity {
                Text(rarity)
                    .font(.roboto(11, .medium))
                    .monospacedDigit()
                    .foregroundStyle(p.accent)
                    .lineLimit(1)
                    .frame(width: 46, height: 20)
                    .fluxGlass(Capsule(), tint: p.accent.opacity(0.22), fallbackTint: p.accent.opacity(0.16))
                    .opacity(showsRarity ? 1 : 0)
                    .animation(.easeOut(duration: 0.25), value: showsRarity)
            }
        }
        .frame(height: height)
    }
}

/// Star amount, e.g. "★ 4 125" with the SF star glyph.
struct StarAmount: View {
    let value: Int
    var font: Font = .roboto(15, .medium)
    @Environment(\.palette) private var p

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "star.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Tokens.Brand.gold)
            Text(NFTStats.grouped(value))
                .font(font)
                .monospacedDigit()
                .foregroundStyle(p.text)
        }
    }
}

// MARK: - Static previews (catalog, chat, grids)

/// Pre-rendered gift tile: one bitmap made off the main thread at the display size and cached.
/// Shows a flat backdrop colour until the bitmap is ready.
struct NFTPreviewTile: View {
    let modelFile: String
    let backdrop: NFTBackdrop
    let pattern: NFTPattern
    let size: CGFloat
    @Environment(\.displayScale) private var scale
    @State private var loaded: LoadedImage?

    private var key: String {
        NFTAssets.previewKey(modelFile: modelFile, backdrop: backdrop, pattern: pattern, size: size)
    }

    var body: some View {
        let shown = (loaded?.key == key ? loaded?.image : nil) ?? NFTAssets.shared.cachedImage(key)
        ZStack {
            if let shown {
                Image(uiImage: shown)
                    .resizable()
                    .interpolation(.medium)
            } else {
                RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                    .fill(backdrop.edgeColor.opacity(0.7))
            }
        }
        .frame(width: size, height: size)
        .task(id: key) {
            guard NFTAssets.shared.cachedImage(key) == nil else { return }
            let requested = key
            if let image = await NFTAssets.shared.preview(modelFile: modelFile, backdrop: backdrop, pattern: pattern,
                                                           size: size, scale: scale) {
                loaded = LoadedImage(key: requested, image: image)
            }
        }
    }
}

struct LoadedImage {
    let key: String
    let image: UIImage
}

/// Transparent model image downsampled to its display size off the main thread.
struct NFTThumbImage: View {
    let file: String
    let size: CGFloat
    @Environment(\.displayScale) private var scale
    @State private var loaded: LoadedImage?

    private var key: String { NFTAssets.thumbKey(file: file, points: size, scale: scale) }

    var body: some View {
        let shown = (loaded?.key == key ? loaded?.image : nil) ?? NFTAssets.shared.cachedImage(key)
        ZStack {
            if let shown {
                Image(uiImage: shown)
                    .resizable()
                    .interpolation(.medium)
                    .scaledToFit()
            }
        }
        .frame(width: size, height: size)
        .task(id: key) {
            guard NFTAssets.shared.cachedImage(key) == nil else { return }
            let requested = key
            if let image = await NFTAssets.shared.smallThumbnail(file, points: size, scale: scale) {
                loaded = LoadedImage(key: requested, image: image)
            }
        }
    }
}

// MARK: - Confetti (Core Animation, GPU)

/// Confetti burst that flies up from the bottom edge and falls back under gravity.
/// CAEmitterLayer renders on the GPU; cells and images are built ahead of time and the burst
/// itself only flips `birthRate`, so nothing is allocated or laid out while it plays.
struct ConfettiEmitter: UIViewRepresentable {
    let trigger: Int
    let colors: [UIColor]

    func makeUIView(context: Context) -> ConfettiEmitterView {
        ConfettiEmitterView(frame: .zero)
    }

    func updateUIView(_ view: ConfettiEmitterView, context: Context) {
        view.setColors(colors)
        view.fireIfNeeded(trigger)
    }
}

final class ConfettiEmitterView: UIView {
    override class var layerClass: AnyClass { CAEmitterLayer.self }
    private var emitter: CAEmitterLayer { layer as! CAEmitterLayer }
    private var colors: [UIColor] = []
    private var lastTrigger: Int?
    private var builtFor: CGSize = .zero

    private static let shapes: [CGImage] = {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        let rect = UIGraphicsImageRenderer(size: CGSize(width: 12, height: 6), format: format).image { ctx in
            UIColor.white.setFill()
            UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: 12, height: 6), cornerRadius: 1.5).fill()
        }
        let dot = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8), format: format).image { _ in
            UIColor.white.setFill()
            UIBezierPath(ovalIn: CGRect(x: 0, y: 0, width: 8, height: 8)).fill()
        }
        return [rect.cgImage, dot.cgImage].compactMap { $0 }
    }()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        emitter.birthRate = 0
        emitter.emitterShape = .line
        emitter.renderMode = .unordered
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        emitter.emitterPosition = CGPoint(x: bounds.midX, y: bounds.maxY + 12)
        emitter.emitterSize = CGSize(width: bounds.width, height: 1)
        if bounds.size != builtFor { rebuildCells() }
    }

    func setColors(_ newColors: [UIColor]) {
        guard newColors != colors else { return }
        colors = newColors
        rebuildCells()
    }

    func fireIfNeeded(_ trigger: Int) {
        defer { lastTrigger = trigger }
        guard let last = lastTrigger, trigger != last else { return }
        emitter.beginTime = CACurrentMediaTime()
        emitter.birthRate = 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            self?.emitter.birthRate = 0
        }
    }

    private func rebuildCells() {
        builtFor = bounds.size
        let height = max(bounds.height, 400)
        let palette = colors.isEmpty ? [UIColor.white] : colors
        let screenScale: CGFloat = 3
        var cells: [CAEmitterCell] = []
        for color in palette {
            for image in Self.shapes {
                let cell = CAEmitterCell()
                cell.contents = image
                cell.color = color.cgColor
                cell.birthRate = 32
                cell.lifetime = 2.6
                cell.velocity = height * 1.55
                cell.velocityRange = height * 0.3
                cell.emissionLongitude = -.pi / 2
                cell.emissionRange = .pi / 8
                cell.yAcceleration = height * 1.8
                cell.spin = 3.5
                cell.spinRange = 9
                cell.scale = 1 / screenScale
                cell.scaleRange = 0.35 / screenScale
                cell.alphaSpeed = -0.3
                cells.append(cell)
            }
        }
        emitter.emitterCells = cells
    }
}

// MARK: - Haptics

/// One light tick per roulette step (stronger as it slows), a rigid thud when a stage stops.
@MainActor
final class RouletteFeedback {
    private let tickGenerator = UIImpactFeedbackGenerator(style: .light)
    private let stopGenerator = UIImpactFeedbackGenerator(style: .rigid)
    private let successGenerator = UINotificationFeedbackGenerator()

    func prepare() {
        tickGenerator.prepare()
        stopGenerator.prepare()
        successGenerator.prepare()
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

    func success() {
        guard Haptics.enabled else { return }
        successGenerator.notificationOccurred(.success)
    }
}
