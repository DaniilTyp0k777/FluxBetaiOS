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

/// Themes from styles.css `body[data-theme=...]`.
enum FluxTheme: String, CaseIterable, Identifiable {
    case dark, midnight, slate, light

    var id: String { rawValue }

    var titleKey: String { "theme_\(rawValue)" }

    var palette: Palette {
        switch self {
        case .dark:
            return Palette(bg: 0x0F172A, surface: 0x1E293B, surface2: 0x0B1220, border: 0x334155,
                           text: 0xFFFFFF, muted: 0x94A3B8, accent: 0x3B82F6, accent2: 0x2563EB, isLight: false)
        case .midnight:
            return Palette(bg: 0x020617, surface: 0x0B2A4A, surface2: 0x071A30, border: 0x16324F,
                           text: 0xE5E7EB, muted: 0x93A4B8, accent: 0x38BDF8, accent2: 0x0284C7, isLight: false)
        case .slate:
            return Palette(bg: 0x0B1220, surface: 0x111B2F, surface2: 0x0B1220, border: 0x1F2A44,
                           text: 0xFFFFFF, muted: 0x94A3B8, accent: 0x22C55E, accent2: 0x16A34A, isLight: false)
        case .light:
            return Palette(bg: 0xF1F5F9, surface: 0xFFFFFF, surface2: 0xFFFFFF, border: 0xE2E8F0,
                           text: 0x0F172A, muted: 0x64748B, accent: 0x2563EB, accent2: 0x1D4ED8, isLight: true)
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

    // Chat colors are fixed in the web build (not themed). Light theme gets readable equivalents.
    let chatBackground: Color
    let bubbleOut: Color
    let bubbleIn: Color
    let inputBar: Color
    let timeOut: Color
    let timeIn: Color
    let readTick: Color
    let danger = Color(hex: 0xEF4444)
    let success = Color(hex: 0x22C55E)

    init(bg: UInt32, surface: UInt32, surface2: UInt32, border: UInt32, text: UInt32, muted: UInt32,
         accent: UInt32, accent2: UInt32, isLight: Bool) {
        self.bg = Color(hex: bg)
        self.surface = Color(hex: surface)
        self.surface2 = Color(hex: surface2)
        self.border = Color(hex: border)
        self.text = Color(hex: text)
        self.muted = Color(hex: muted)
        self.accent = Color(hex: accent)
        self.accent2 = Color(hex: accent2)
        self.isLight = isLight
        if isLight {
            chatBackground = Color(hex: 0xE7EDF3)
            bubbleOut = Color(hex: 0xE1EFFE)
            bubbleIn = Color(hex: 0xFFFFFF)
            inputBar = Color(hex: 0xFFFFFF)
            timeOut = Color(hex: 0x5B7FA6)
            timeIn = Color(hex: 0x8B9AAA)
            readTick = Color(hex: 0x2563EB)
        } else {
            chatBackground = Color(hex: 0x0E1621)
            bubbleOut = Color(hex: 0x2B5278)
            bubbleIn = Color(hex: 0x182533)
            inputBar = Color(hex: 0x17212B)
            timeOut = Color(hex: 0x8FAAC3)
            timeIn = Color(hex: 0x8B9AAA)
            readTick = Color(hex: 0x93C5FD)
        }
    }

    var colorScheme: ColorScheme { isLight ? .light : .dark }

    var avatarGradient: LinearGradient {
        LinearGradient(colors: [accent, accent2], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

private struct PaletteKey: EnvironmentKey {
    static let defaultValue: Palette = FluxTheme.dark.palette
}

extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}
