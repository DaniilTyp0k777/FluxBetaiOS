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
            Menu {
                Picker("", selection: value) {
                    ForEach(PrivacyLevel.allCases) { level in
                        Text(settings.t(level.titleKey)).tag(level)
                    }
                }
            } label: {
                Chevron(value: settings.t(value.wrappedValue.titleKey))
            }
        }
    }
}

struct AppearanceSettings: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.palette) private var p

    var body: some View {
        SectionLabel(text: settings.t("theme"))
        HStack(spacing: 10) {
            ForEach(FluxTheme.allCases) { theme in
                let pal = theme.palette
                let active = settings.theme == theme
                Button {
                    Haptics.selection()
                    withAnimation(.easeInOut(duration: 0.2)) { settings.theme = theme }
                } label: {
                    VStack(spacing: 6) {
                        VStack(alignment: .trailing, spacing: 4) {
                            RoundedRectangle(cornerRadius: 6).fill(pal.bubbleIn).frame(width: 34, height: 10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            RoundedRectangle(cornerRadius: 6).fill(pal.accent).frame(width: 30, height: 10)
                        }
                        .padding(8)
                        .frame(height: 58)
                        .background(pal.chatBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(active ? p.accent : p.border, lineWidth: active ? 2 : 1))
                        Text(settings.t(theme.titleKey))
                            .font(.roboto(12, active ? .medium : .regular))
                            .foregroundStyle(active ? p.accent : p.muted)
                    }
                }
                .buttonStyle(PressableStyle())
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }

        SectionLabel(text: settings.t("preview"))
        VStack(spacing: 4) {
            previewBubble(settings.t("preview_in"), out: false)
            previewBubble(settings.t("preview_out"), out: true)
        }
        .padding(10)
        .background(p.chatBackground, in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))

        SettingsRow(icon: "textformat.size", title: settings.t("message_font_size"), subtitle: "\(Int(settings.messageFontSize)) pt")
        Slider(value: $settings.messageFontSize, in: 12...20, step: 1)
            .padding(.horizontal, 6)
        SettingsRow(icon: "app.badge", title: settings.t("bubble_radius"), subtitle: "\(Int(settings.bubbleRadius)) pt")
        Slider(value: $settings.bubbleRadius, in: 4...24, step: 1)
            .padding(.horizontal, 6)
        Button(settings.t("reset")) {
            withAnimation { settings.resetAppearance() }
            Haptics.success()
        }
        .font(.roboto(14, .medium))
        .foregroundStyle(p.accent)
        .padding(.top, 6)
    }

    private func previewBubble(_ text: String, out: Bool) -> some View {
        let r = CGFloat(settings.bubbleRadius)
        return HStack {
            if out { Spacer(minLength: 40) }
            Text(text)
                .font(.roboto(CGFloat(settings.messageFontSize)))
                .foregroundStyle(p.text)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(UnevenRoundedRectangle(topLeadingRadius: r, bottomLeadingRadius: out ? r : 4,
                                                   bottomTrailingRadius: out ? 4 : r, topTrailingRadius: r, style: .continuous)
                    .fill(out ? p.bubbleOut : p.bubbleIn))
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
