import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

/// Linear blend of two 0xRRGGBB colours: `t` = 0 gives `a`, 1 gives `b`.
func blendHex(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
    func ch(_ v: UInt32, _ s: UInt32) -> Double { Double((v >> s) & 0xFF) }
    func mix(_ s: UInt32) -> UInt32 {
        UInt32(max(0, min(255, (ch(a, s) * (1 - t) + ch(b, s) * t).rounded())))
    }
    return (mix(16) << 16) | (mix(8) << 8) | mix(0)
}

/// Light / dark / follow the system.
enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var titleKey: String { "appearance_\(rawValue)" }
    var icon: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }
}

/// Accent colour used for buttons, outgoing bubbles, badges and the selected tab.
enum AccentChoice: String, CaseIterable, Identifiable {
    case blue, violet, green, orange, pink, teal, red
    var id: String { rawValue }

    var hex: UInt32 {
        switch self {
        case .blue: return 0x3B82F6
        case .violet: return 0x8B5CF6
        case .green: return 0x22C55E
        case .orange: return 0xF97316
        case .pink: return 0xEC4899
        case .teal: return 0x14B8A6
        case .red: return 0xEF4444
        }
    }

    var hex2: UInt32 {
        switch self {
        case .blue: return 0x2563EB
        case .violet: return 0x7C3AED
        case .green: return 0x16A34A
        case .orange: return 0xEA580C
        case .pink: return 0xDB2777
        case .teal: return 0x0D9488
        case .red: return 0xDC2626
        }
    }

    var color: Color { Color(hex: hex) }
}

/// Chat wallpaper presets: a base colour plus three soft drifting colour spots.
enum WallpaperTheme: String, CaseIterable, Identifiable {
    case classic, green, purple, sunset, ocean, graphite
    var id: String { rawValue }
    var titleKey: String { "wallpaper_\(rawValue)" }

    /// [base, spot1, spot2, spot3]
    func hexes(dark: Bool, accent: AccentChoice) -> [UInt32] {
        switch (self, dark) {
        case (.classic, true):
            return [0x0E1621, blendHex(accent.hex, 0x0E1621, 0.72), blendHex(accent.hex2, 0x0E1621, 0.80), 0x1B2636]
        case (.classic, false):
            return [0xDDE6EF, blendHex(accent.hex, 0xFFFFFF, 0.72), blendHex(accent.hex2, 0xEEF2F7, 0.80), 0xC9D7E6]
        case (.green, true): return [0x0A1F17, 0x14532D, 0x0F3D2E, 0x1F5A40]
        case (.green, false): return [0xE1F3E7, 0xB6E2C4, 0xD3F0DB, 0x9FD6B2]
        case (.purple, true): return [0x140F26, 0x3B1F6E, 0x2A1650, 0x52206A]
        case (.purple, false): return [0xEEE8FA, 0xD5C7F4, 0xE7DAF7, 0xC7B2EF]
        case (.sunset, true): return [0x1F1018, 0x6B2A3A, 0x7A3B1E, 0x45194A]
        case (.sunset, false): return [0xFDEDE3, 0xF8C6B2, 0xF5B2C2, 0xFAD6A2]
        case (.ocean, true): return [0x081A26, 0x0E4A6B, 0x0B3550, 0x0F6070]
        case (.ocean, false): return [0xE0F2F8, 0xB2DEEE, 0xC8EAF5, 0x9FD4E4]
        case (.graphite, true): return [0x111317, 0x2B3038, 0x1D2127, 0x373D46]
        case (.graphite, false): return [0xECEEF1, 0xD6DAE0, 0xE3E6EA, 0xC9CED6]
        }
    }
}

struct Palette {
    let bg: Color
    let surface: Color
    let surface2: Color
    let border: Color
    let text: Color
    let muted: Color
    let accent: Color
    let accent2: Color
    let isLight: Bool
    let accentChoice: AccentChoice
    let wallpaper: WallpaperTheme

    let chatBackground: Color
    let wallColors: [Color]
    let bubbleOut: Color
    let bubbleIn: Color
    let bubbleOutText: Color
    let inputBar: Color
    let timeOut: Color
    let timeIn: Color
    let readTick: Color
    /// Hairline rim on glass / material surfaces.
    let glassRim: Color
    /// Extra fill layered over the fallback material so glass stays readable on any backdrop.
    let glassFill: Color
    /// Grouped-list card background (Settings).
    let card: Color
    let danger = Color(hex: 0xEF4444)
    let success = Color(hex: 0x22C55E)

    init(dark: Bool, accent: AccentChoice, wallpaper: WallpaperTheme) {
        isLight = !dark
        accentChoice = accent
        self.wallpaper = wallpaper
        self.accent = Color(hex: accent.hex)
        accent2 = Color(hex: accent.hex2)
        let walls = wallpaper.hexes(dark: dark, accent: accent)
        chatBackground = Color(hex: walls[0])
        wallColors = walls.map { Color(hex: $0) }
        if dark {
            bg = Color(hex: 0x0F172A)
            surface = Color(hex: 0x1E293B)
            surface2 = Color(hex: 0x0B1220)
            border = Color(hex: 0x334155)
            text = Color(hex: 0xFFFFFF)
            muted = Color(hex: 0x94A3B8)
            card = Color(hex: 0x1A2436)
            bubbleOut = Color(hex: blendHex(accent.hex, 0x0F172A, 0.42))
            bubbleIn = Color(hex: 0x1C2736)
            bubbleOutText = .white
            inputBar = Color(hex: 0x17212B)
            timeOut = Color.white.opacity(0.62)
            timeIn = Color(hex: 0x8B9AAA)
            readTick = Color(hex: blendHex(accent.hex, 0xFFFFFF, 0.55))
            glassRim = Color.white.opacity(0.14)
            glassFill = Color(hex: 0x0F172A, opacity: 0.32)
        } else {
            bg = Color(hex: 0xF2F4F8)
            surface = Color(hex: 0xFFFFFF)
            surface2 = Color(hex: 0xFFFFFF)
            border = Color(hex: 0xE2E8F0)
            text = Color(hex: 0x0F172A)
            muted = Color(hex: 0x64748B)
            card = Color(hex: 0xFFFFFF)
            bubbleOut = Color(hex: blendHex(accent.hex, 0xFFFFFF, 0.80))
            bubbleIn = Color(hex: 0xFFFFFF)
            bubbleOutText = Color(hex: 0x0F172A)
            inputBar = Color(hex: 0xFFFFFF)
            timeOut = Color(hex: blendHex(accent.hex2, 0x475569, 0.45))
            timeIn = Color(hex: 0x8B9AAA)
            readTick = Color(hex: accent.hex2)
            glassRim = Color.white.opacity(0.75)
            glassFill = Color.white.opacity(0.45)
        }
    }

    var colorScheme: ColorScheme { isLight ? .light : .dark }

    var avatarGradient: LinearGradient {
        LinearGradient(colors: [accent, accent2], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = Palette(dark: true, accent: .blue, wallpaper: .classic)
}

extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}
