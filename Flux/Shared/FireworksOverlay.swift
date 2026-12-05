import UIKit

/// Full-screen fireworks above the whole app (including the floating gift card and safe areas).
/// A non-interactive view is added to the key window only while it plays. The emitter is built ahead
/// of time (`prepare`); the burst only toggles `birthRate` once. Speed and gravity are fractions of
/// the screen height, so on every iPhone the particles reach about the middle of the screen.
@MainActor
final class FireworksOverlay {
    static let shared = FireworksOverlay()

    private let view: UIView = {
        let view = UIView(frame: .zero)
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        return view
    }()
    private var emitters: [CAEmitterLayer] = []
    private var colors: [UIColor] = []
    private var builtFor: CGSize = .zero
    private var removeWork: DispatchWorkItem?

    private static let shapes: [CGImage] = {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        func image(_ size: CGSize, _ draw: @escaping (CGRect) -> Void) -> CGImage? {
            UIGraphicsImageRenderer(size: size, format: format).image { _ in
                UIColor.white.setFill()
                draw(CGRect(origin: .zero, size: size))
            }.cgImage
        }
        return [
            image(CGSize(width: 12, height: 6)) { UIBezierPath(roundedRect: $0, cornerRadius: 1.5).fill() },
            image(CGSize(width: 8, height: 8)) { UIBezierPath(ovalIn: $0).fill() },
            image(CGSize(width: 4, height: 14)) { UIBezierPath(roundedRect: $0, cornerRadius: 2).fill() },
        ].compactMap { $0 }
    }()

    private var keyWindow: UIWindow? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        return scene?.windows.first { $0.isKeyWindow } ?? scene?.windows.first
    }

    /// Builds the emitter for these colours (call a moment before `fire`).
    func prepare(colors newColors: [UIColor]) {
        guard let window = keyWindow else { return }
        let size = window.bounds.size
        guard newColors != colors || size != builtFor || emitters.isEmpty else { return }
        colors = newColors.isEmpty ? [.white] : newColors
        builtFor = size
        view.frame = window.bounds
        emitters.forEach { $0.removeFromSuperlayer() }
        // One line emitter along the whole bottom edge: a single salvo across the full width.
        let line = makeEmitter(position: CGPoint(x: size.width / 2, y: size.height + 8),
                               size: CGSize(width: size.width, height: 1), height: size.height)
        emitters = [line]
        view.layer.addSublayer(line)
    }

    private func makeEmitter(position: CGPoint, size: CGSize, height h: CGFloat) -> CAEmitterLayer {
        let emitter = CAEmitterLayer()
        emitter.emitterShape = .line
        emitter.emitterPosition = position
        emitter.emitterSize = size
        emitter.renderMode = .unordered
        emitter.birthRate = 0
        // Apex = v^2 / (2g). v = 1.1 h, g = 1.2 h -> apex ~ 0.5 h (middle of the screen) at ~0.9 s,
        // with the velocity range giving 0.42 ... 0.58 h. Particles fade out over ~1.9 s.
        let speed = h * 1.1
        let gravity = h * 1.2
        let perCell = Float(max(220 / max(colors.count * Self.shapes.count, 1), 4)) / 0.12
        var cells: [CAEmitterCell] = []
        for color in colors {
            for image in Self.shapes {
                let cell = CAEmitterCell()
                cell.contents = image
                cell.contentsScale = 3
                cell.color = color.cgColor
                cell.birthRate = perCell
                cell.lifetime = 1.9
                cell.lifetimeRange = 0.25
                cell.velocity = speed
                cell.velocityRange = h * 0.08
                cell.emissionLongitude = -.pi / 2
                cell.emissionRange = .pi / 12
                cell.yAcceleration = gravity
                cell.spin = 3
                cell.spinRange = 8
                cell.scale = 1
                cell.scaleRange = 0.45
                cell.alphaSpeed = -0.5
                cells.append(cell)
            }
        }
        emitter.emitterCells = cells
        return emitter
    }

    private var firedTokens: Set<String> = []
    private var lastFire: Date = .distantPast

    /// One salvo from the bottom edge (emission open for 0.12 s), gone within ~2.2 s.
    /// `token` identifies the upgrade: the same token never fires twice, so re-renders or
    /// re-opening the screen cannot replay it.
    func fire(token: String, colors newColors: [UIColor]) {
        guard !firedTokens.contains(token), Date().timeIntervalSince(lastFire) > 2.5 else { return }
        firedTokens.insert(token)
        lastFire = Date()
        prepare(colors: newColors)
        guard let window = keyWindow, !emitters.isEmpty else { return }
        removeWork?.cancel()
        if view.superview !== window {
            view.removeFromSuperview()
            window.addSubview(view)
        }
        view.frame = window.bounds
        window.bringSubviewToFront(view)
        let now = CACurrentMediaTime()
        emitters.forEach {
            $0.beginTime = now
            $0.birthRate = 1
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            self?.emitters.forEach { $0.birthRate = 0 }
        }
        let work = DispatchWorkItem { [weak self] in self?.view.removeFromSuperview() }
        removeWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4, execute: work)
    }
}
