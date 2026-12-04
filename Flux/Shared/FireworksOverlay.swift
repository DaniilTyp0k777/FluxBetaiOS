import UIKit

/// Full-screen fireworks above the whole app (including the floating gift card and safe areas).
/// A non-interactive view is added to the key window only while it plays. Emitter layers and cells
/// are built ahead of time (`prepare`); a burst only toggles `birthRate`, in three salvos.
/// Speeds and gravity are fractions of the screen height, so particles reach 70-100% of the height
/// on every iPhone.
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

    /// Builds emitters for these colours (call a few seconds before `fire`).
    func prepare(colors newColors: [UIColor]) {
        guard let window = keyWindow else { return }
        let size = window.bounds.size
        guard newColors != colors || size != builtFor || emitters.isEmpty else { return }
        colors = newColors.isEmpty ? [.white] : newColors
        builtFor = size
        view.frame = window.bounds
        emitters.forEach { $0.removeFromSuperlayer() }
        emitters = []
        let h = size.height
        let w = size.width
        // Line emitter along the whole bottom edge + four fountains.
        let line = makeEmitter(shape: .line, position: CGPoint(x: w / 2, y: h + 12),
                               size: CGSize(width: w, height: 1), height: h, birthRate: 16, spread: .pi / 14)
        emitters.append(line)
        for fraction: CGFloat in [0.12, 0.38, 0.62, 0.88] {
            emitters.append(makeEmitter(shape: .point, position: CGPoint(x: w * fraction, y: h + 12),
                                        size: .zero, height: h, birthRate: 8, spread: .pi / 7))
        }
        emitters.forEach { view.layer.addSublayer($0) }
    }

    private func makeEmitter(shape: CAEmitterLayerEmitterShape, position: CGPoint, size: CGSize, height h: CGFloat,
                             birthRate: Float, spread: CGFloat) -> CAEmitterLayer {
        let emitter = CAEmitterLayer()
        emitter.emitterShape = shape
        emitter.emitterPosition = position
        emitter.emitterSize = size
        emitter.renderMode = .unordered
        emitter.birthRate = 0
        let gravity = h * 1.15
        let speed = h * 1.4 // apex = v^2 / 2g ~ 0.85 h; with the range 0.69 h ... 1.0 h
        var cells: [CAEmitterCell] = []
        for color in colors {
            for image in Self.shapes {
                let cell = CAEmitterCell()
                cell.contents = image
                cell.contentsScale = 3
                cell.color = color.cgColor
                cell.birthRate = birthRate
                cell.lifetime = 2.7
                cell.lifetimeRange = 0.3
                cell.velocity = speed
                cell.velocityRange = h * 0.14
                cell.emissionLongitude = -.pi / 2
                cell.emissionRange = spread
                cell.yAcceleration = gravity
                cell.spin = 3
                cell.spinRange = 8
                cell.scale = 1
                cell.scaleRange = 0.45
                cell.alphaSpeed = -0.3
                cells.append(cell)
            }
        }
        emitter.emitterCells = cells
        return emitter
    }

    /// Three salvos, ~0.3 s apart. The overlay is removed once the particles are gone.
    func fire(colors newColors: [UIColor]) {
        prepare(colors: newColors)
        guard let window = keyWindow, !emitters.isEmpty else { return }
        removeWork?.cancel()
        if view.superview !== window {
            view.removeFromSuperview()
            window.addSubview(view)
        }
        view.frame = window.bounds
        window.bringSubviewToFront(view)
        for delay in [0.0, 0.3, 0.6] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self else { return }
                self.emitters.forEach { $0.birthRate = 1 }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { [weak self] in
                    self?.emitters.forEach { $0.birthRate = 0 }
                }
            }
        }
        let work = DispatchWorkItem { [weak self] in self?.view.removeFromSuperview() }
        removeWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.0, execute: work)
    }
}
