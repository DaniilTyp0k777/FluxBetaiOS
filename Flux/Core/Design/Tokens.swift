import SwiftUI

/// Sizes and radii from styles.css / auth.css. See DESIGN_SPEC.md sections 2 and 5.
enum Tokens {
    enum Radius {
        static let bubble: CGFloat = 16
        static let bubbleTail: CGFloat = 4
        static let toast: CGFloat = 14
        static let row: CGFloat = 14
        static let sidebarAction: CGFloat = 14
        static let tile: CGFloat = 12
        static let menuItem: CGFloat = 12
        static let image: CGFloat = 12
        static let card: CGFloat = 12
        static let input: CGFloat = 8
        static let pill: CGFloat = 20
    }

    enum Size {
        static let chatAvatar: CGFloat = 50
        static let settingsAvatar: CGFloat = 52
        static let inputIcon: CGFloat = 42
        static let headerAction: CGFloat = 36
        static let sidebarAction: CGFloat = 44
        static let badge: CGFloat = 20
        static let glyph: CGFloat = 22
        static let rowIcon: CGFloat = 34
        static let minHit: CGFloat = 44
        static let headerHeight: CGFloat = 56
    }

    enum Gradient {
        static let authBackground = LinearGradient(
            colors: [Color(hex: 0x0088CC), Color(hex: 0x00BCD4)],
            startPoint: .topLeading, endPoint: .bottomTrailing)
        static let logo = LinearGradient(
            stops: [
                .init(color: Color(hex: 0x38BDF8), location: 0),
                .init(color: Color(hex: 0x7C3AED), location: 0.55),
                .init(color: Color(hex: 0xF97316), location: 1),
            ],
            startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    enum Brand {
        static let telegramBlue = Color(hex: 0x0088CC)
        static let gold = Color(hex: 0xFACC15)
        static let goldInk = Color(hex: 0x0B1220)
    }
}

/// Star-shaped Flux logo (auth.html, viewBox 0 0 64 64).
struct FluxLogoShape: Shape {
    func path(in rect: CGRect) -> Path {
        let pts: [CGPoint] = [
            .init(x: 32, y: 6), .init(x: 40.2, y: 22.6), .init(x: 58.5, y: 25.3), .init(x: 45.2, y: 38.3),
            .init(x: 48.3, y: 56.5), .init(x: 32, y: 48.4), .init(x: 15.7, y: 56.5), .init(x: 18.8, y: 38.3),
            .init(x: 5.5, y: 25.3), .init(x: 23.8, y: 22.6),
        ]
        let sx = rect.width / 64, sy = rect.height / 64
        var path = Path()
        for (i, p) in pts.enumerated() {
            let q = CGPoint(x: rect.minX + p.x * sx, y: rect.minY + p.y * sy)
            if i == 0 { path.move(to: q) } else { path.addLine(to: q) }
        }
        path.closeSubpath()
        return path
    }
}
