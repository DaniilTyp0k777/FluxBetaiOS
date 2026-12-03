import SwiftUI
import SwiftData

/// New contact modal: find a local account by email or @username (GET /api/users/by-email).
struct NewContactSheet: View {
    let me: Account
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var toasts: ToastCenter
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var p
    @State private var query = ""

    var body: some View {
        let results = session.search(query, excluding: me.id)
        VStack(spacing: 0) {
            SheetHeader(title: settings.t("new_contact"), cancel: settings.t("cancel")) { dismiss() }
            VStack(alignment: .leading, spacing: 12) {
                ThemedField(placeholder: settings.t("contact_query_placeholder"), text: $query)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.emailAddress)
                Text(settings.t("contact_hint"))
                    .font(.roboto(12))
                    .foregroundStyle(p.muted)
            }
            .padding(16)
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(results) { acc in
                        Button { start(acc) } label: { PersonRow(account: acc) }
                            .buttonStyle(RowPressStyle())
                    }
                    if !query.trimmed.isEmpty && results.isEmpty {
                        Text(settings.t("user_not_found"))
                            .font(.roboto(14))
                            .foregroundStyle(p.muted)
                            .padding(24)
                    }
                }
            }
        }
        .background(p.bg.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func start(_ acc: Account) {
        let chat = ChatService(context: context).openDirect(owner: me, peer: acc)
        Haptics.success()
        dismiss()
        router.openChat(chat.id)
    }
}

/// Create group / channel modals with the member picker (showPickMembersModal).
struct CreateGroupSheet: View {
    let me: Account
    let kind: ChatKind
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var toasts: ToastCenter
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var p
    @State private var title = ""
    @State private var about = ""
    @State private var selected: Set<UUID> = []

    var body: some View {
        let candidates = session.allAccounts().filter { $0.id != me.id }
        VStack(spacing: 0) {
            SheetHeader(title: settings.t(kind == .channel ? "new_channel" : "new_group"), cancel: settings.t("cancel")) { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ThemedField(placeholder: settings.t(kind == .channel ? "channel_name" : "group_name"), text: $title)
                    if kind == .channel {
                        ThemedField(placeholder: settings.t("description_optional"), text: $about, axis: .vertical)
                    }
                    if !candidates.isEmpty {
                        SectionLabel(text: settings.t("add_members"))
                        VStack(spacing: 0) {
                            ForEach(candidates) { acc in
                                Button { toggle(acc.id) } label: {
                                    HStack {
                                        PersonRow(account: acc)
                                        Image(systemName: selected.contains(acc.id) ? "checkmark.circle.fill" : "circle")
                                            .font(.system(size: 22))
                                            .foregroundStyle(selected.contains(acc.id) ? p.accent : p.border)
                                            .padding(.trailing, 15)
                                    }
                                }
                                .buttonStyle(RowPressStyle())
                            }
                        }
                        .background(p.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.row))
                    }
                    PrimaryButton(title: settings.t("create")) { create() }
                        .padding(.top, 8)
                }
                .padding(16)
            }
        }
        .background(p.bg.ignoresSafeArea())
        .presentationDetents([.large])
    }

    private func toggle(_ id: UUID) {
        Haptics.selection()
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }

    private func create() {
        guard !title.trimmed.isEmpty else {
            toasts.show(settings.t("enter_name"), .error)
            return
        }
        let chat = ChatService(context: context).createGroup(owner: me, kind: kind, title: title, about: about,
                                                             members: Array(selected))
        Haptics.success()
        dismiss()
        router.openChat(chat.id)
    }
}

struct SheetHeader: View {
    let title: String
    let cancel: String
    var onCancel: () -> Void
    @Environment(\.palette) private var p

    var body: some View {
        ZStack {
            Text(title)
                .font(.roboto(17, .medium, relativeTo: .headline))
                .foregroundStyle(p.text)
            HStack {
                Button(cancel, action: onCancel)
                    .font(.roboto(16))
                    .foregroundStyle(p.accent)
                Spacer()
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 56)
        .overlay(alignment: .bottom) { Rectangle().fill(p.border).frame(height: 1) }
    }
}
