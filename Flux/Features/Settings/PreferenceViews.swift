import SwiftUI
import SwiftData

struct NotificationsSettings: View {
    @EnvironmentObject private var settings: AppSettings
    var body: some View {
        SettingsToggleRow(icon: "bell", title: settings.t("notif_messages"), subtitle: settings.t("notif_messages_sub"), isOn: $settings.notifications)
        SettingsToggleRow(icon: "speaker.wave.2", title: settings.t("notif_sound"), isOn: $settings.notificationSound)
        SettingsToggleRow(icon: "text.bubble", title: settings.t("notif_preview"), isOn: $settings.messagePreview)
        SettingsToggleRow(icon: "hand.tap", title: settings.t("haptics"), subtitle: settings.t("haptics_sub"), isOn: $settings.haptics)
    }
}

struct PrivacySettings: View {
    @EnvironmentObject private var settings: AppSettings
    var body: some View {
        privacyRow("eye", "privacy_last_seen", $settings.lastSeenPrivacy)
        privacyRow("person.crop.circle", "privacy_avatar", $settings.avatarPrivacy)
        privacyRow("arrowshape.turn.up.right", "privacy_forwards", $settings.forwardPrivacy)
        privacyRow("gift", "privacy_gifts", $settings.giftPrivacy)
        SettingsRow(icon: "lock.shield", title: settings.t("privacy_local"), subtitle: settings.t("privacy_local_sub"))
    }

    private func privacyRow(_ icon: String, _ key: String, _ value: Binding<PrivacyLevel>) -> some View {
        SettingsRow(icon: icon, title: settings.t(key)) {
            GlassMenuButton(accessibilityLabel: settings.t(key)) {
                PrivacyLevel.allCases.map { level in
                    GlassMenuItem(title: settings.t(level.titleKey),
                                  systemImage: level == .everybody ? "globe" : level == .contacts ? "person.2" : "lock",
                                  checked: value.wrappedValue == level) {
                        value.wrappedValue = level
                    }
                }
            } label: {
                Chevron(value: settings.t(value.wrappedValue.titleKey))
                    .contentShape(Rectangle())
            }
        }
    }
}

struct AppearanceSettings: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.palette) private var p
    @Namespace private var modeNS

    private let themeAnimation = Animation.easeInOut(duration: 0.35)

    var body: some View {
        AppearancePreview()

        SectionLabel(text: settings.t("appearance_mode"))
        HStack(spacing: 4) {
            ForEach(AppearanceMode.allCases) { mode in
                let active = settings.appearance == mode
                Button {
                    Haptics.selection()
                    withAnimation(themeAnimation) { settings.appearance = mode }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: mode.icon).font(.system(size: 13, weight: .semibold))
                        Text(settings.t(mode.titleKey)).font(.roboto(14, .medium))
                    }
                    .foregroundStyle(active ? Color.white : p.text)
                    .frame(maxWidth: .infinity, minHeight: 38)
                    .background {
                        if active {
                            Capsule().fill(p.accent).matchedGeometryEffect(id: "mode", in: modeNS)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(PressableStyle())
            }
        }
        .padding(4)
        .fluxGlass(Capsule(), fallbackTint: p.glassFill)

        SectionLabel(text: settings.t("accent_color"))
        HStack(spacing: 0) {
            ForEach(AccentChoice.allCases) { choice in
                let active = settings.accent == choice
                Button {
                    Haptics.selection()
                    withAnimation(themeAnimation) { settings.accent = choice }
                } label: {
                    ZStack {
                        Circle().fill(choice.color).frame(width: 30, height: 30)
                        Circle().stroke(choice.color, lineWidth: 2).frame(width: 38, height: 38)
                            .opacity(active ? 1 : 0)
                            .scaleEffect(active ? 1 : 0.7)
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white)
                            .opacity(active ? 1 : 0)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Circle())
                }
                .buttonStyle(PressableStyle())
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .padding(.vertical, 6)
        .background(p.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

        SectionLabel(text: settings.t("wallpaper"))
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(WallpaperTheme.allCases) { theme in
                    let active = settings.wallpaper == theme
                    let pal = Palette(dark: !p.isLight, accent: settings.accent, wallpaper: theme)
                    Button {
                        Haptics.selection()
                        withAnimation(themeAnimation) { settings.wallpaper = theme }
                    } label: {
                        VStack(spacing: 6) {
                            ZStack {
                                ChatWallpaper(animated: false)
                                VStack(spacing: 5) {
                                    Capsule().fill(pal.bubbleIn).frame(width: 34, height: 9)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Capsule().fill(pal.bubbleOut).frame(width: 30, height: 9)
                                        .frame(maxWidth: .infinity, alignment: .trailing)
                                }
                                .padding(9)
                            }
                            .environment(\.palette, pal)
                            .frame(width: 72, height: 96)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(active ? p.accent : p.border, lineWidth: active ? 2.5 : 1))
                            Text(settings.t(theme.titleKey))
                                .font(.roboto(12, active ? .medium : .regular))
                                .foregroundStyle(active ? p.accent : p.muted)
                        }
                    }
                    .buttonStyle(PressableStyle())
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 2)
        }
        SettingsToggleRow(icon: "wind", title: settings.t("wallpaper_motion"), isOn: $settings.animatedWallpaper)

        SectionLabel(text: settings.t("message_font_size"))
        sliderCard(value: $settings.messageFontSize, range: 12...20, small: "textformat.size.smaller",
                   large: "textformat.size.larger", label: "\(Int(settings.messageFontSize)) pt")
        SectionLabel(text: settings.t("bubble_radius"))
        sliderCard(value: $settings.bubbleRadius, range: 4...24, small: "square", large: "circle",
                   label: "\(Int(settings.bubbleRadius)) pt")

        Button {
            withAnimation(themeAnimation) { settings.resetAppearance() }
            Haptics.success()
        } label: {
            Text(settings.t("reset"))
                .font(.roboto(15, .medium))
                .foregroundStyle(p.accent)
                .frame(maxWidth: .infinity, minHeight: 46)
                .fluxGlass(Capsule(), interactive: true, fallbackTint: p.glassFill)
                .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
        .padding(.top, 8)
    }

    private func sliderCard(value: Binding<Double>, range: ClosedRange<Double>, small: String, large: String,
                            label: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: small).font(.system(size: 13)).foregroundStyle(p.muted)
            Slider(value: value, in: range, step: 1)
                .tint(p.accent)
                .onChange(of: value.wrappedValue) { _, _ in Haptics.selection() }
            Image(systemName: large).font(.system(size: 17)).foregroundStyle(p.muted)
            Text(label)
                .font(.roboto(13, .medium).monospacedDigit())
                .foregroundStyle(p.text)
                .frame(width: 44, alignment: .trailing)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(p.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// Live preview: the real wallpaper, a glass header, two bubbles and a glass input, all in the
/// current theme, radius and text size.
struct AppearancePreview: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.palette) private var p

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Circle().fill(p.avatarGradient).frame(width: 28, height: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Flux").font(.roboto(13, .medium)).foregroundStyle(p.text)
                    Text(settings.t("last_seen_recently")).font(.roboto(10)).foregroundStyle(p.muted)
                }
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .fluxGlass(Capsule(), fallbackTint: p.glassFill)
            Spacer(minLength: 4)
            PreviewBubble(text: settings.t("preview_in"), out: false)
            PreviewBubble(text: settings.t("preview_out"), out: true)
            HStack(spacing: 8) {
                Image(systemName: "paperclip").font(.system(size: 14))
                    .frame(width: 32, height: 32)
                    .fluxGlass(Circle(), fallbackTint: p.glassFill)
                Text(settings.t("message_placeholder"))
                    .font(.roboto(13)).foregroundStyle(p.muted)
                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                    .padding(.horizontal, 12)
                    .fluxGlass(Capsule(), fallbackTint: p.glassFill)
                Image(systemName: "mic").font(.system(size: 14))
                    .frame(width: 32, height: 32)
                    .fluxGlass(Circle(), fallbackTint: p.glassFill)
            }
            .foregroundStyle(p.muted)
        }
        .padding(10)
        .frame(height: 250)
        .background { ChatWallpaper(animated: settings.animatedWallpaper && !settings.reduceAnimations) }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(p.border.opacity(0.6), lineWidth: 1))
    }
}

private struct PreviewBubble: View {
    let text: String
    let out: Bool
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.palette) private var p

    var body: some View {
        HStack {
            if out { Spacer(minLength: 40) }
            HStack(alignment: .lastTextBaseline, spacing: 6) {
                Text(text)
                    .font(.roboto(CGFloat(settings.messageFontSize)))
                    .foregroundStyle(out ? p.bubbleOutText : p.text)
                Text("12:30")
                    .font(.roboto(10))
                    .foregroundStyle(out ? p.timeOut : p.timeIn)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(BubbleShape(radius: CGFloat(settings.bubbleRadius), outgoing: out, tail: true)
                .fill(out ? p.bubbleOut : p.bubbleIn))
            .shadow(color: .black.opacity(p.isLight ? 0.08 : 0.18), radius: 1.5, y: 1)
            if !out { Spacer(minLength: 40) }
        }
    }
}

struct LanguageSettings: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.palette) private var p

    var body: some View {
        ForEach(AppLanguage.allCases) { lang in
            Button {
                Haptics.selection()
                settings.language = lang
            } label: {
                SettingsRow(icon: "globe", title: lang.nativeName) {
                    if settings.language == lang {
                        Image(systemName: "checkmark").foregroundStyle(p.accent).font(.system(size: 15, weight: .semibold))
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }
}

struct PowerSettings: View {
    @EnvironmentObject private var settings: AppSettings
    var body: some View {
        SettingsToggleRow(icon: "bolt", title: settings.t("reduce_animations"), subtitle: settings.t("reduce_animations_sub"), isOn: $settings.reduceAnimations)
        SettingsToggleRow(icon: "play.rectangle", title: settings.t("autoplay_media"), isOn: $settings.autoplayMedia)
    }
}

struct StorageSettings: View {
    let me: Account
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var toasts: ToastCenter
    @Environment(\.modelContext) private var context
    @Environment(\.palette) private var p
    @State private var stats: (chats: Int, messages: Int, media: Int) = (0, 0, 0)

    var body: some View {
        SettingsRow(icon: "bubble.left.and.bubble.right", title: settings.t("storage_chats"), subtitle: "\(stats.chats)")
        SettingsRow(icon: "text.bubble", title: settings.t("storage_messages"), subtitle: "\(stats.messages)")
        SettingsRow(icon: "photo.on.rectangle", title: settings.t("storage_media"),
                    subtitle: Formatters.bytes.string(fromByteCount: Int64(stats.media)))
        Button {
            ImageStore.shared.clear()
            URLCache.shared.removeAllCachedResponses()
            try? FileManager.default.contentsOfDirectory(at: FileManager.default.temporaryDirectory, includingPropertiesForKeys: nil)
                .forEach { try? FileManager.default.removeItem(at: $0) }
            toasts.show(settings.t("cache_cleared"), .success)
        } label: {
            SettingsRow(icon: "trash", title: settings.t("clear_cache"), iconTint: p.danger)
        }
        .buttonStyle(.plain)
        .onAppear(perform: load)
    }

    private func load() {
        let owner = me.id
        let chats = (try? context.fetch(FetchDescriptor<Chat>(predicate: #Predicate<Chat> { $0.ownerID == owner }))) ?? []
        var count = 0
        var bytes = 0
        for chat in chats {
            let cid = chat.id
            let msgs = (try? context.fetch(FetchDescriptor<Message>(predicate: #Predicate<Message> { $0.chatID == cid }))) ?? []
            count += msgs.count
            bytes += msgs.reduce(0) { $0 + $1.fileSize }
        }
        stats = (chats.count, count, bytes)
    }
}

struct DevicesSettings: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.palette) private var p
    var body: some View {
        SettingsRow(icon: "iphone", title: UIDevice.current.name,
                    subtitle: "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion) · Flux \(Bundle.main.appVersion)") {
            Text(settings.t("this_device")).font(.roboto(12)).foregroundStyle(p.success)
        }
        SettingsRow(icon: "wifi.slash", title: settings.t("offline_mode"), subtitle: settings.t("offline_mode_sub"))
    }
}

struct FoldersSettings: View {
    @EnvironmentObject private var settings: AppSettings
    var body: some View {
        SettingsToggleRow(icon: "folder", title: settings.t("show_folders"), subtitle: settings.t("show_folders_sub"), isOn: $settings.showFolders)
        ForEach(ChatFolder.allCases) { folder in
            SettingsRow(icon: "line.3.horizontal.decrease", title: settings.t(folder.titleKey))
        }
    }
}

struct AdvancedSettings: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var toasts: ToastCenter
    var body: some View {
        Button {
            settings.resetAppearance()
            toasts.show(settings.t("settings_reset"), .success)
        } label: {
            SettingsRow(icon: "arrow.counterclockwise", title: settings.t("reset_settings"))
        }
        .buttonStyle(.plain)
        SettingsRow(icon: "externaldrive", title: settings.t("data_location"), subtitle: settings.t("data_location_sub"))
        SettingsRow(icon: "key", title: settings.t("password_storage"), subtitle: settings.t("password_storage_sub"))
    }
}
