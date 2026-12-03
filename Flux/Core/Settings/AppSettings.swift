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

    @Published var theme: FluxTheme { didSet { store.set(theme.rawValue, forKey: "settings.theme") } }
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
        theme = FluxTheme(rawValue: s.string(forKey: "settings.theme") ?? "") ?? .dark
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

    func resetAppearance() {
        theme = .dark
        messageFontSize = 14
        bubbleRadius = 16
    }

    /// Spring used across the app; collapses to a fade when animations are reduced.
    var spring: Animation {
        reduceAnimations ? .easeOut(duration: 0.12) : .spring(response: 0.32, dampingFraction: 0.86)
    }
}
