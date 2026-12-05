import SwiftUI

/// Chat wallpaper: base colour, three large soft colour spots that drift very slowly, and a muted
/// pattern of simple outline symbols. The spots are radial gradients moved only by offset (cheap,
/// no blur pass); the pattern is drawn once by a Canvas and redrawn only when the size changes.
struct ChatWallpaper: View {
    var animated: Bool = true
    @Environment(\.palette) private var p
    @State private var drift = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let d = max(w, h)
            ZStack {
                p.wallColors[0]
                spot(p.wallColors[1], size: d * 0.95)
                    .offset(x: drift ? -w * 0.22 : w * 0.18, y: drift ? -h * 0.28 : -h * 0.12)
                spot(p.wallColors[2], size: d * 0.85)
                    .offset(x: drift ? w * 0.26 : -w * 0.1, y: drift ? h * 0.08 : h * 0.3)
                spot(p.wallColors[3], size: d * 0.7)
                    .offset(x: drift ? w * 0.05 : w * 0.3, y: drift ? h * 0.34 : -h * 0.02)
                WallpaperPattern(color: p.isLight ? Color.black.opacity(0.06) : Color.white.opacity(0.045))
            }
            .frame(width: w, height: h)
            .clipped()
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .onAppear {
            guard animated else { return }
            withAnimation(.easeInOut(duration: 16).repeatForever(autoreverses: true)) { drift = true }
        }
    }

    private func spot(_ color: Color, size: CGFloat) -> some View {
        Circle()
            .fill(RadialGradient(colors: [color, color.opacity(0)], center: .center,
                                 startRadius: 0, endRadius: size / 2))
            .frame(width: size, height: size)
    }
}

/// Repeating outline symbols (SF Symbols only), slightly rotated, very low contrast.
struct WallpaperPattern: View {
    let color: Color
    private static let symbols = ["star", "heart", "paperplane", "bubble.left", "music.note", "camera",
                                  "gift", "moon", "cloud", "leaf", "bolt", "face.smiling", "sparkles", "bell"]

    var body: some View {
        Canvas(rendersAsynchronously: true) { ctx, size in
            let resolved = Self.symbols.map { ctx.resolve(Image(systemName: $0)) }
            let step: CGFloat = 54
            var row = 0
            var y: CGFloat = 16
            while y < size.height + step {
                var x: CGFloat = row.isMultiple(of: 2) ? 14 : 14 + step / 2
                var col = 0
                while x < size.width + step {
                    let index = (row * 5 + col * 3) % resolved.count
                    var symbol = resolved[index]
                    symbol.shading = .color(color)
                    var c = ctx
                    c.translateBy(x: x, y: y)
                    c.rotate(by: .degrees(Double((row * 37 + col * 23) % 50) - 25))
                    c.draw(symbol, in: CGRect(x: -10, y: -10, width: 20, height: 20))
                    x += step
                    col += 1
                }
                y += step * 0.86
                row += 1
            }
        }
        .drawingGroup()
    }
}
