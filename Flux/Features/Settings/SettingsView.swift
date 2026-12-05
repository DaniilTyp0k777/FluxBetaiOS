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

    /// Filled glyph used on the coloured tile in the grouped list.
    var tileIcon: String {
        switch self {
        case .myProfile: return "person.crop.circle.fill"
        case .edit: return "pencil"
        case .notifications: return "bell.fill"
        case .privacy: return "lock.fill"
        case .appearance: return "paintbrush.fill"
        case .language: return "globe"
        case .power: return "bolt.fill"
        case .storage: return "internaldrive.fill"
        case .devices: return "iphone"
        case .folders: return "folder.fill"
        case .advanced: return "slider.horizontal.3"
        case .stars: return "star.fill"
        case .fluxplus: return "sparkles"
        case .gifts: return "gift.fill"
        }
    }

    /// A different colour for every category.
    var tileColor: Color {
        switch self {
        case .myProfile: return Color(hex: 0x3B82F6)
        case .edit: return Color(hex: 0x64748B)
        case .notifications: return Color(hex: 0xEF4444)
        case .privacy: return Color(hex: 0x6366F1)
        case .appearance: return Color(hex: 0x06B6D4)
        case .language: return Color(hex: 0x8B5CF6)
        case .power: return Color(hex: 0xF59E0B)
        case .storage: return Color(hex: 0x22C55E)
        case .devices: return Color(hex: 0xF97316)
        case .folders: return Color(hex: 0x0EA5E9)
        case .advanced: return Color(hex: 0x78716C)
        case .stars: return Color(hex: 0xEAB308)
        case .fluxplus: return Color(hex: 0xA855F7)
        case .gifts: return Color(hex: 0xEC4899)
        }
    }
}

/// Settings tab: glass top buttons (search, "Edit"), profile header with the gift orbit that
/// shrinks / stretches with scrolling, inset grouped cards with coloured icon tiles.
struct SettingsView: View {
    let me: Account
    var active: Bool = true
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var router: Router
    @Environment(\.palette) private var p
    @Query private var gifts: [OwnedGift]
    @State private var confirmLogout = false
    @State private var collapsed = false
    @State private var searching = false
    @State private var query = ""
    @State private var opened: OwnedGift?
    @FocusState private var searchFocused: Bool

    init(me: Account, active: Bool = true) {
        self.me = me
        self.active = active
        let id = me.id
        _gifts = Query(filter: #Predicate<OwnedGift> { $0.ownerID == id },
                       sort: [SortDescriptor(\OwnedGift.createdAt, order: .reverse)])
    }

    private let groups: [[SettingsSection]] = [
        [.myProfile, .edit],
        [.notifications, .privacy, .appearance, .language, .folders],
        [.power, .storage, .devices, .advanced],
        [.stars, .fluxplus, .gifts],
    ]

    private var filteredGroups: [[SettingsSection]] {
        let q = query.trimmed.lowercased()
        guard !q.isEmpty else { return groups }
        let hits = groups.joined().filter { settings.t($0.titleKey).lowercased().contains(q) }
        return hits.isEmpty ? [] : [Array(hits)]
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if !searching {
                    profileHeader
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
                VStack(spacing: 18) {
                    ForEach(Array(filteredGroups.enumerated()), id: \.offset) { _, group in
                        groupCard(group)
                    }
                    if !searching {
                        Button { confirmLogout = true } label: {
                            Text(settings.t("log_out"))
                                .font(.roboto(16, .medium))
                                .foregroundStyle(p.danger)
                                .frame(maxWidth: .infinity, minHeight: 50)
                                .background(p.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(GroupRowPressStyle(shape: RoundedRectangle(cornerRadius: 16, style: .continuous)))
                        Text("Flux for iOS \(Bundle.main.appVersion)")
                            .font(.roboto(12))
                            .foregroundStyle(p.muted)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, searching ? 8 : 4)
                .padding(.bottom, 110)
            }
        }
        .coordinateSpace(name: "settingsScroll")
        .scrollDismissesKeyboard(.immediately)
        .onPreferenceChange(HeaderOffsetKey.self) { y in
            let now = y < -150
            if now != collapsed { withAnimation(.easeOut(duration: 0.2)) { collapsed = now } }
        }
        .safeAreaInset(edge: .top, spacing: 0) { topBar }
        .background(p.bg.ignoresSafeArea())
        .animation(settings.spring, value: searching)
        .confirmationDialog(settings.t("log_out_confirm"), isPresented: $confirmLogout, titleVisibility: .visible) {
            Button(settings.t("log_out"), role: .destructive) {
                Haptics.medium()
                session.signOut()
            }
        }
        .floatingCover(item: $opened) { owned in GiftDetailSheet(owned: owned, me: me) }
    }

    // MARK: Top bar

    private var topBar: some View {
        GlassGroup(spacing: 10) {
            HStack(spacing: 10) {
                if searching {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(p.muted)
                        TextField("", text: $query, prompt: Text(settings.t("search")).foregroundStyle(p.muted))
                            .font(.roboto(15))
                            .foregroundStyle(p.text)
                            .focused($searchFocused)
                            .autocorrectionDisabled()
                    }
                    .padding(.horizontal, 14)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .fluxGlass(Capsule(), fallbackTint: p.glassFill)
                    .transition(.opacity.combined(with: .scale(scale: 0.95, anchor: .leading)))
                    capsuleButton(settings.t("cancel")) {
                        query = ""
                        searchFocused = false
                        withAnimation(settings.spring) { searching = false }
                    }
                } else {
                    GlassCircleButton(systemName: "magnifyingglass", size: 44) {
                        withAnimation(settings.spring) { searching = true }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { searchFocused = true }
                    }
                    .accessibilityLabel(settings.t("search"))
                    Spacer(minLength: 0)
                    Text(me.name)
                        .font(.roboto(16, .bold))
                        .foregroundStyle(p.text)
                        .lineLimit(1)
                        .padding(.horizontal, 18)
                        .frame(height: 40)
                        .fluxGlass(Capsule(), fallbackTint: p.glassFill)
                        .opacity(collapsed ? 1 : 0)
                        .scaleEffect(collapsed ? 1 : 0.85)
                    Spacer(minLength: 0)
                    capsuleButton(settings.t("edit_short")) { router.open(.section(.edit)) }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 2)
        .padding(.bottom, 8)
        .background {
            LinearGradient(stops: [.init(color: p.bg, location: 0), .init(color: p.bg.opacity(0.9), location: 0.55),
                                   .init(color: p.bg.opacity(0), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .top)
                .opacity(collapsed || searching ? 1 : 0)
                .allowsHitTesting(false)
        }
    }

    private func capsuleButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            Text(title)
                .font(.roboto(15, .medium))
                .foregroundStyle(p.text)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .fluxGlass(Capsule(), interactive: true, fallbackTint: p.glassFill)
                .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
    }

    // MARK: Profile header

    private var profileHeader: some View {
        let visible = gifts.filter { !$0.isHidden }
        let pinned = visible.filter(\.isPinned)
        let orbitGifts = Array((pinned.isEmpty ? visible.filter(\.isNFT) : pinned).prefix(8))
        return GeometryReader { geo in
            let y = geo.frame(in: .named("settingsScroll")).minY
            let pull = max(y, 0)
            let push = min(y, 0)
            let scale = pull > 0 ? 1 + pull / 500 : max(0.6, 1 + push / 420)
            VStack(spacing: 6) {
                ZStack {
                    GiftOrbitView(gifts: orbitGifts, avatarSize: 100, paused: !active) { opened = $0 }
                    AvatarView(title: me.name, data: me.avatarData, cacheKey: me.id.uuidString, size: 100,
                               fill: AnyShapeStyle(Tokens.Brand.gold), ink: Tokens.Brand.goldInk)
                        .shadow(color: .black.opacity(p.isLight ? 0.12 : 0.35), radius: 14, y: 6)
                }
                .frame(height: 200)
                .scaleEffect(scale, anchor: .bottom)
                HStack(spacing: 6) {
                    Text(me.name)
                        .font(.roboto(24, .bold, relativeTo: .title2))
                        .foregroundStyle(p.text)
                        .lineLimit(1)
                    if me.fluxPlusActive {
                        Image(systemName: "sparkles")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Tokens.Gradient.logo)
                    }
                }
                Text(me.handle)
                    .font(.roboto(15))
                    .foregroundStyle(p.muted)
                    .lineLimit(1)
                Button { router.open(.section(.stars)) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "star.fill").foregroundStyle(Tokens.Brand.gold)
                        Text("\(me.stars)").font(.roboto(15, .bold).monospacedDigit()).foregroundStyle(p.text)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(p.muted)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 36)
                    .fluxGlass(Capsule(), interactive: true, fallbackTint: p.glassFill)
                    .contentShape(Capsule())
                }
                .buttonStyle(PressableStyle())
                .padding(.top, 6)
            }
            .frame(maxWidth: .infinity)
            .opacity(Double(1 + push / 260))
            .offset(y: push * -0.35)
            .preference(key: HeaderOffsetKey.self, value: y)
        }
        .frame(height: 330)
    }

    // MARK: Groups

    private func groupCard(_ group: [SettingsSection]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(group.enumerated()), id: \.element.id) { index, section in
                Button {
                    Haptics.selection()
                    router.open(.section(section))
                } label: { row(section) }
                .buttonStyle(GroupRowPressStyle(shape: Rectangle()))
                if index < group.count - 1 {
                    Rectangle().fill(p.border.opacity(p.isLight ? 1 : 0.6)).frame(height: 0.5).padding(.leading, 58)
                }
            }
        }
        .background(p.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func row(_ section: SettingsSection) -> some View {
        HStack(spacing: 14) {
            Image(systemName: section.tileIcon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(section.tileColor.gradient, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            Text(settings.t(section.titleKey))
                .font(.roboto(16, relativeTo: .body))
                .foregroundStyle(p.text)
                .lineLimit(1)
            Spacer(minLength: 8)
            Group {
                if section == .stars {
                    Text("\(me.stars)")
                } else if section == .language {
                    Text(settings.language.nativeName)
                } else if section == .devices {
                    Text("1")
                } else if section == .appearance {
                    Text(settings.t(settings.appearance.titleKey))
                } else if section == .fluxplus && me.fluxPlusActive {
                    Text(settings.t("active")).foregroundStyle(p.success)
                }
            }
            .font(.roboto(15))
            .foregroundStyle(p.muted)
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(p.muted.opacity(0.7))
        }
        .padding(.leading, 14)
        .padding(.trailing, 14)
        .frame(minHeight: 50)
        .contentShape(Rectangle())
    }
}

private struct HeaderOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// Grouped-row press: a soft wash plus a slight scale.
struct GroupRowPressStyle<S: Shape>: ButtonStyle {
    let shape: S
    @Environment(\.palette) private var p
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(p.text.opacity(configuration.isPressed ? 0.07 : 0), in: shape)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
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
