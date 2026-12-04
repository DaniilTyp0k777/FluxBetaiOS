import SwiftUI
import SwiftData
import PhotosUI

struct MyProfileView: View {
    let me: Account
    @Query private var gifts: [OwnedGift]
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var router: Router
    @Environment(\.palette) private var p
    @State private var opened: OwnedGift?

    init(me: Account) {
        self.me = me
        let id = me.id
        _gifts = Query(filter: #Predicate<OwnedGift> { $0.ownerID == id }, sort: [SortDescriptor(\OwnedGift.createdAt, order: .reverse)])
    }

    var body: some View {
        let visible = gifts.filter { !$0.isHidden }
        let pinned = visible.filter(\.isPinned)
        let orbitGifts = pinned.isEmpty ? Array(visible.filter(\.isNFT).prefix(6)) : pinned
        let worn = visible.first { $0.isWorn }
        VStack(spacing: 14) {
            ZStack {
                GiftOrbitView(gifts: orbitGifts, avatarSize: 104) { opened = $0 }
                AvatarView(title: me.name, data: me.avatarData, cacheKey: me.id.uuidString, size: 104,
                           fill: AnyShapeStyle(Tokens.Brand.gold), ink: Tokens.Brand.goldInk)
            }
            .frame(height: 214)
            HStack(spacing: 6) {
                Text(me.name)
                    .font(.roboto(22, .bold, relativeTo: .title2))
                    .foregroundStyle(p.text)
                if let worn, let look = worn.nftLook, let image = NFTAssets.shared.thumbnail(look.model.file) {
                    Button { opened = worn } label: {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 26, height: 26)
                    }
                    .buttonStyle(PressableStyle())
                }
            }
            Text(me.handle)
                .font(.roboto(14))
                .foregroundStyle(p.accent)
            if !me.bio.isEmpty {
                Text(me.bio)
                    .font(.roboto(14))
                    .foregroundStyle(p.muted)
                    .multilineTextAlignment(.center)
            }
            SettingsRow(icon: "envelope", title: me.email, subtitle: settings.t("email_label"))
            SettingsRow(icon: "calendar", title: me.createdAt.formatted(date: .long, time: .omitted),
                        subtitle: settings.t("member_since"))
            Button { router.open(.section(.edit)) } label: {
                SettingsRow(icon: "pencil", title: settings.t("section_edit")) { Chevron() }
            }
            .buttonStyle(.plain)
            if !visible.isEmpty {
                SectionLabel(text: settings.t("section_gifts") + " · \(visible.count)")
                GiftGrid(gifts: Array(visible.prefix(9)), me: me)
            }
        }
        .sheet(item: $opened) { owned in GiftDetailSheet(owned: owned, me: me) }
    }
}

struct EditProfileView: View {
    let me: Account
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var toasts: ToastCenter
    @EnvironmentObject private var router: Router
    @Environment(\.palette) private var p

    @State private var name = ""
    @State private var username = ""
    @State private var bio = ""
    @State private var avatar: Data?
    @State private var removeAvatar = false
    @State private var photo: PhotosPickerItem?
    @State private var oldPassword = ""
    @State private var newPassword = ""
    @State private var confirmDelete = false
    @State private var loaded = false

    var body: some View {
        VStack(spacing: 12) {
            PhotosPicker(selection: $photo, matching: .images) {
                ZStack(alignment: .bottomTrailing) {
                    AvatarView(title: name.isEmpty ? me.name : name,
                               data: removeAvatar ? nil : (avatar ?? me.avatarData),
                               cacheKey: "edit-\(me.id.uuidString)-\(avatar?.count ?? 0)", size: 96,
                               fill: AnyShapeStyle(Tokens.Brand.gold), ink: Tokens.Brand.goldInk)
                    Image(systemName: "camera.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(p.accent, in: Circle())
                        .overlay(Circle().stroke(p.bg, lineWidth: 2))
                }
            }
            .accessibilityLabel(settings.t("change_photo"))
            if avatar != nil || (me.avatarData != nil && !removeAvatar) {
                Button(settings.t("remove_photo")) {
                    avatar = nil
                    removeAvatar = true
                }
                .font(.roboto(13))
                .foregroundStyle(p.danger)
            }

            SectionLabel(text: settings.t("full_name_label"))
            ThemedField(placeholder: settings.t("full_name_label"), text: $name)
            SectionLabel(text: settings.t("username_label"))
            ThemedField(placeholder: "username", text: $username)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            SectionLabel(text: settings.t("bio"))
            ThemedField(placeholder: settings.t("bio_placeholder"), text: $bio, axis: .vertical)
            PrimaryButton(title: settings.t("save")) { save() }
                .padding(.top, 6)

            SectionLabel(text: settings.t("change_password"))
            SecureField("", text: $oldPassword, prompt: Text(settings.t("current_password")).foregroundStyle(p.muted))
                .modifier(SecureFieldStyle())
            SecureField("", text: $newPassword, prompt: Text(settings.t("new_password")).foregroundStyle(p.muted))
                .modifier(SecureFieldStyle())
            PrimaryButton(title: settings.t("change_password"), color: p.surface) { changePassword() }

            Button { confirmDelete = true } label: {
                SettingsRow(icon: "trash", title: settings.t("delete_account"), iconTint: p.danger)
            }
            .buttonStyle(.plain)
            .padding(.top, 12)
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            name = me.name
            username = me.username
            bio = me.bio
        }
        .onChange(of: photo) { _, item in
            guard let item else { return }
            Task {
                if let raw = try? await item.loadTransferable(type: Data.self),
                   let data = ImageStore.downsample(raw, maxPixel: 512) {
                    avatar = data
                    removeAvatar = false
                }
            }
        }
        .confirmationDialog(settings.t("delete_account_confirm"), isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(settings.t("delete_account"), role: .destructive) { session.deleteCurrentAccount() }
        }
    }

    private func save() {
        do {
            try session.updateProfile(name: name, username: username, bio: bio, avatar: avatar, removeAvatar: removeAvatar)
            ImageStore.shared.clear()
            toasts.show(settings.t("profile_saved"), .success)
            router.back()
        } catch let e as AuthError {
            toasts.show(settings.t(e.key), .error)
        } catch {
            toasts.show(settings.t("save_failed"), .error)
        }
    }

    private func changePassword() {
        do {
            try session.changePassword(current: oldPassword, new: newPassword)
            oldPassword = ""
            newPassword = ""
            toasts.show(settings.t("password_changed"), .success)
        } catch let e as AuthError {
            toasts.show(settings.t(e.key), .error)
        } catch {
            toasts.show(settings.t("save_failed"), .error)
        }
    }
}

private struct SecureFieldStyle: ViewModifier {
    @Environment(\.palette) private var p
    func body(content: Content) -> some View {
        content
            .font(.roboto(15))
            .foregroundStyle(p.text)
            .textContentType(.password)
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .background(p.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous).stroke(p.border, lineWidth: 1))
    }
}
