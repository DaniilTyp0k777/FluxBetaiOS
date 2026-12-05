import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case en, ru, uk

    var id: String { rawValue }

    var nativeName: String {
        switch self {
        case .en: return "English"
        case .ru: return "Русский"
        case .uk: return "Українська"
        }
    }

    static var systemDefault: AppLanguage {
        let code = Locale.preferredLanguages.first?.prefix(2).lowercased() ?? "en"
        return AppLanguage(rawValue: String(code)) ?? .en
    }
}

enum PrivacyLevel: String, CaseIterable, Identifiable {
    case everybody, contacts, nobody
    var id: String { rawValue }
    var titleKey: String { "privacy_\(rawValue)" }
}

/// Replaces `tg_settings` from localStorage.
final class AppSettings: ObservableObject {
    private let store = UserDefaults.standard

    @Published var appearance: AppearanceMode { didSet { store.set(appearance.rawValue, forKey: "settings.appearance") } }
    @Published var accent: AccentChoice { didSet { store.set(accent.rawValue, forKey: "settings.accent") } }
    @Published var wallpaper: WallpaperTheme { didSet { store.set(wallpaper.rawValue, forKey: "settings.wallpaper") } }
    @Published var animatedWallpaper: Bool { didSet { store.set(animatedWallpaper, forKey: "settings.wallpaperMotion") } }
    /// Archived chat IDs (kept outside the SwiftData schema so no store migration is needed).
    @Published var archivedChats: Set<String> { didSet { store.set(Array(archivedChats), forKey: "settings.archivedChats") } }
    @Published var language: AppLanguage { didSet { store.set(language.rawValue, forKey: "settings.language") } }
    @Published var messageFontSize: Double { didSet { store.set(messageFontSize, forKey: "settings.fontSize") } }
    @Published var bubbleRadius: Double { didSet { store.set(bubbleRadius, forKey: "settings.bubbleRadius") } }
    @Published var notifications: Bool { didSet { store.set(notifications, forKey: "settings.notifications") } }
    @Published var notificationSound: Bool { didSet { store.set(notificationSound, forKey: "settings.sound") } }
    @Published var messagePreview: Bool { didSet { store.set(messagePreview, forKey: "settings.preview") } }
    @Published var haptics: Bool { didSet { store.set(haptics, forKey: "settings.haptics") } }
    @Published var reduceAnimations: Bool { didSet { store.set(reduceAnimations, forKey: "settings.reduceAnimations") } }
    @Published var autoplayMedia: Bool { didSet { store.set(autoplayMedia, forKey: "settings.autoplay") } }
    @Published var showFolders: Bool { didSet { store.set(showFolders, forKey: "settings.folders") } }
    @Published var lastSeenPrivacy: PrivacyLevel { didSet { store.set(lastSeenPrivacy.rawValue, forKey: "settings.privacy.lastSeen") } }
    @Published var avatarPrivacy: PrivacyLevel { didSet { store.set(avatarPrivacy.rawValue, forKey: "settings.privacy.avatar") } }
    @Published var forwardPrivacy: PrivacyLevel { didSet { store.set(forwardPrivacy.rawValue, forKey: "settings.privacy.forward") } }
    @Published var giftPrivacy: PrivacyLevel { didSet { store.set(giftPrivacy.rawValue, forKey: "settings.privacy.gifts") } }

    init() {
        let s = UserDefaults.standard
        // Migrate the old single "theme" value (dark / midnight / slate / light).
        let legacy = s.string(forKey: "settings.theme")
        appearance = AppearanceMode(rawValue: s.string(forKey: "settings.appearance") ?? "")
            ?? (legacy == "light" ? .light : .dark)
        accent = AccentChoice(rawValue: s.string(forKey: "settings.accent") ?? "")
            ?? (legacy == "midnight" ? .teal : legacy == "slate" ? .green : .blue)
        wallpaper = WallpaperTheme(rawValue: s.string(forKey: "settings.wallpaper") ?? "") ?? .classic
        animatedWallpaper = s.object(forKey: "settings.wallpaperMotion") as? Bool ?? true
        archivedChats = Set(s.stringArray(forKey: "settings.archivedChats") ?? [])
        language = AppLanguage(rawValue: s.string(forKey: "settings.language") ?? "") ?? .systemDefault
        messageFontSize = s.object(forKey: "settings.fontSize") as? Double ?? 14
        bubbleRadius = s.object(forKey: "settings.bubbleRadius") as? Double ?? 16
        notifications = s.object(forKey: "settings.notifications") as? Bool ?? true
        notificationSound = s.object(forKey: "settings.sound") as? Bool ?? true
        messagePreview = s.object(forKey: "settings.preview") as? Bool ?? true
        haptics = s.object(forKey: "settings.haptics") as? Bool ?? true
        reduceAnimations = s.object(forKey: "settings.reduceAnimations") as? Bool ?? false
        autoplayMedia = s.object(forKey: "settings.autoplay") as? Bool ?? true
        showFolders = s.object(forKey: "settings.folders") as? Bool ?? true
        lastSeenPrivacy = PrivacyLevel(rawValue: s.string(forKey: "settings.privacy.lastSeen") ?? "") ?? .everybody
        avatarPrivacy = PrivacyLevel(rawValue: s.string(forKey: "settings.privacy.avatar") ?? "") ?? .everybody
        forwardPrivacy = PrivacyLevel(rawValue: s.string(forKey: "settings.privacy.forward") ?? "") ?? .everybody
        giftPrivacy = PrivacyLevel(rawValue: s.string(forKey: "settings.privacy.gifts") ?? "") ?? .everybody
    }

    func t(_ key: String) -> String { L10n.string(key, language) }

    func palette(system: ColorScheme) -> Palette {
        let dark: Bool
        switch appearance {
        case .system: dark = system == .dark
        case .light: dark = false
        case .dark: dark = true
        }
        return Palette(dark: dark, accent: accent, wallpaper: wallpaper)
    }

    func isArchived(_ id: UUID) -> Bool { archivedChats.contains(id.uuidString) }

    func toggleArchive(_ id: UUID) {
        let key = id.uuidString
        if archivedChats.contains(key) { archivedChats.remove(key) } else { archivedChats.insert(key) }
    }

    func resetAppearance() {
        appearance = .dark
        accent = .blue
        wallpaper = .classic
        animatedWallpaper = true
        messageFontSize = 14
        bubbleRadius = 16
    }

    /// Spring used across the app; collapses to a fade when animations are reduced.
    var spring: Animation {
        reduceAnimations ? .easeOut(duration: 0.12) : .spring(response: 0.32, dampingFraction: 0.86)
    }
}
