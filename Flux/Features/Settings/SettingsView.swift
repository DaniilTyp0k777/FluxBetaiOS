import SwiftUI
import SwiftData

/// settings.html data-section values.
enum SettingsSection: String, CaseIterable, Identifiable, Hashable {
    case myProfile = "my_profile", edit, notifications, privacy, appearance, language, power, storage, devices, folders, advanced, stars, fluxplus, gifts

    var id: String { rawValue }
    var titleKey: String { "section_\(rawValue)" }

    var icon: String {
        switch self {
        case .myProfile: return "person.crop.circle"
        case .edit: return "pencil"
        case .notifications: return "bell"
        case .privacy: return "lock"
        case .appearance: return "paintbrush"
        case .language: return "globe"
        case .power: return "bolt"
        case .storage: return "internaldrive"
        case .devices: return "iphone"
        case .folders: return "folder"
        case .advanced: return "slider.horizontal.3"
        case .stars: return "star.fill"
        case .fluxplus: return "sparkles"
        case .gifts: return "gift"
        }
    }
}

/// settings.html: profile header (.settings-profile) + menu (.settings-menu-item).
struct SettingsView: View {
    let me: Account
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var router: Router
    @Environment(\.palette) private var p
    @State private var confirmLogout = false

    private let groups: [[SettingsSection]] = [
        [.myProfile, .edit],
        [.notifications, .privacy, .appearance, .language, .folders],
        [.power, .storage, .devices, .advanced],
        [.stars, .fluxplus, .gifts],
    ]

    var body: some View {
        VStack(spacing: 0) {
            FluxHeader(title: settings.t("settings"), onBack: { router.back() })
            ScrollView {
                VStack(spacing: 0) {
                    profile
                    VStack(spacing: 14) {
                        ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                            VStack(spacing: 2) {
                                ForEach(group) { section in
                                    Button {
                                        Haptics.selection()
                                        router.open(.section(section))
                                    } label: { menuItem(section) }
                                    .buttonStyle(MenuPressStyle())
                                }
                            }
                            .padding(6)
                            .background(p.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous).stroke(p.border, lineWidth: 1))
                        }
                        Button { confirmLogout = true } label: {
                            Text(settings.t("log_out"))
                                .font(.roboto(15, .medium))
                                .foregroundStyle(p.danger)
                                .frame(maxWidth: .infinity, minHeight: 48)
                                .background(p.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous).stroke(p.border, lineWidth: 1))
                        }
                        .buttonStyle(PressableStyle())
                        Text("Flux for iOS \(Bundle.main.appVersion)")
                            .font(.roboto(12))
                            .foregroundStyle(p.muted)
                            .padding(.bottom, 24)
                    }
                    .padding(16)
                }
            }
        }
        .background(p.bg.ignoresSafeArea())
        .confirmationDialog(settings.t("log_out_confirm"), isPresented: $confirmLogout, titleVisibility: .visible) {
            Button(settings.t("log_out"), role: .destructive) {
                Haptics.medium()
                session.signOut()
            }
        }
    }

    private var profile: some View {
        VStack(spacing: 10) {
            AvatarView(title: me.name, data: me.avatarData, cacheKey: me.id.uuidString, size: 72,
                       fill: AnyShapeStyle(Tokens.Brand.gold), ink: Tokens.Brand.goldInk)
            VStack(spacing: 2) {
                HStack(spacing: 6) {
                    Text(me.name)
                        .font(.roboto(18, .bold, relativeTo: .title3))
                        .foregroundStyle(p.text)
                        .lineLimit(1)
                    if me.fluxPlusActive {
                        Image(systemName: "sparkles")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Tokens.Gradient.logo)
                    }
                }
                Text("\(me.handle) · \(me.email)")
                    .font(.roboto(13, relativeTo: .subheadline))
                    .foregroundStyle(p.muted)
                    .lineLimit(1)
            }
            Button { router.open(.section(.stars)) } label: {
                HStack(spacing: 6) {
                    Image(systemName: "star.fill").foregroundStyle(Tokens.Brand.gold)
                    Text("\(me.stars)").font(.roboto(14, .medium)).foregroundStyle(p.text)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(p.surface, in: Capsule())
                .overlay(Capsule().stroke(p.border, lineWidth: 1))
            }
            .buttonStyle(PressableStyle())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .padding(.horizontal, 16)
        .overlay(alignment: .bottom) { Rectangle().fill(p.border).frame(height: 1) }
    }

    private func menuItem(_ section: SettingsSection) -> some View {
        HStack(spacing: 12) {
            Image(systemName: section.icon)
                .font(.system(size: 16))
                .foregroundStyle(section == .stars ? Tokens.Brand.gold : p.accent)
                .frame(width: 28)
            Text(settings.t(section.titleKey))
                .font(.roboto(15, relativeTo: .body))
                .foregroundStyle(p.text)
            Spacer()
            if section == .stars {
                Text("\(me.stars)").font(.roboto(13)).foregroundStyle(p.muted)
            } else if section == .language {
                Text(settings.language.nativeName).font(.roboto(13)).foregroundStyle(p.muted)
            } else if section == .fluxplus && me.fluxPlusActive {
                Text(settings.t("active")).font(.roboto(13)).foregroundStyle(p.success)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color(hex: 0x64748B))
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .contentShape(Rectangle())
    }
}

/// .settings-menu-item:hover / .is-active -> border-colored background.
struct MenuPressStyle: ButtonStyle {
    @Environment(\.palette) private var p
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? p.border : Color.clear,
                        in: RoundedRectangle(cornerRadius: Tokens.Radius.menuItem, style: .continuous))
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

extension Bundle {
    var appVersion: String {
        (infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0"
    }
}

/// Routes a section to its screen inside the shared page chrome.
struct SettingsSectionView: View {
    let section: SettingsSection
    let me: Account
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var router: Router
    @Environment(\.palette) private var p

    var body: some View {
        VStack(spacing: 0) {
            FluxHeader(title: settings.t(section.titleKey), onBack: { router.back() })
            ScrollView {
                VStack(spacing: 10) {
                    switch section {
                    case .myProfile: MyProfileView(me: me)
                    case .edit: EditProfileView(me: me)
                    case .notifications: NotificationsSettings()
                    case .privacy: PrivacySettings()
                    case .appearance: AppearanceSettings()
                    case .language: LanguageSettings()
                    case .power: PowerSettings()
                    case .storage: StorageSettings(me: me)
                    case .devices: DevicesSettings()
                    case .folders: FoldersSettings()
                    case .advanced: AdvancedSettings()
                    case .stars: StarsView(me: me)
                    case .fluxplus: FluxPlusView(me: me)
                    case .gifts: MyGiftsView(me: me)
                    }
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(p.bg.ignoresSafeArea())
    }
}
