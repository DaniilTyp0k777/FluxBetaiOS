import SwiftUI
import SwiftData

/// Gift shop: a tab per real collection (plus "All"), each with its card and model preview.
struct GiftShopView: View {
    let me: Account
    let presetRecipientID: UUID?
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var router: Router
    @Environment(\.palette) private var p
    @State private var selected: GiftDefinition?
    @State private var tab: String? = nil

    var body: some View {
        VStack(spacing: 0) {
            FluxHeader(title: settings.t("send_gift"), onBack: { router.back() }) {
                HStack(spacing: 4) {
                    Image(systemName: "star.fill").foregroundStyle(Tokens.Brand.gold)
                    Text("\(me.stars)").font(.roboto(14, .medium)).foregroundStyle(p.text)
                }
                .padding(.trailing, 8)
            }
            tabs
            ScrollView {
                LazyVStack(spacing: 0) {
                if let tab, let gift = GiftCatalog.find(tab) {
                    CollectionShowcase(gift: gift) { selected = gift }
                        .id(gift.id)
                        .padding(16)
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 2), spacing: 10) {
                        ForEach(GiftCatalog.all) { gift in
                            Button {
                                Haptics.selection()
                                selected = gift
                            } label: { GiftCard(gift: gift) }
                            .buttonStyle(PressableStyle())
                        }
                    }
                    .padding(16)
                }
                }
            }
        }
        .background(p.bg.ignoresSafeArea())
        .sheet(item: $selected) { gift in
            SendGiftSheet(me: me, gift: gift, presetRecipientID: presetRecipientID)
        }
    }

    private var tabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                tabButton(id: nil, title: settings.t("gifts_all"))
                ForEach(GiftCatalog.all) { gift in
                    tabButton(id: gift.id, title: gift.title)
                }
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 8)
        }
        .background(p.surface)
        .overlay(alignment: .bottom) { Rectangle().fill(p.border).frame(height: 1) }
    }

    private func tabButton(id: String?, title: String) -> some View {
        let active = tab == id
        return Button {
            Haptics.selection()
            tab = id
        } label: {
            Text(title)
                .font(.roboto(13, .medium, relativeTo: .subheadline))
                .foregroundStyle(active ? Color.white : p.muted)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(active ? p.accent : p.surface2))
                .overlay(Capsule().stroke(active ? Color.clear : p.border, lineWidth: 1))
                .animation(.easeOut(duration: 0.15), value: active)
        }
        .buttonStyle(.plain)
    }
}

private struct GiftCard: View {
    let gift: GiftDefinition
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.palette) private var p

    var body: some View {
        let left = GiftStock.remaining(gift)
        VStack(spacing: 6) {
            GiftArtwork(gift: gift, size: 96)
                .frame(height: 100)
            Text(gift.title)
                .font(.roboto(14, .medium))
                .foregroundStyle(p.text)
                .lineLimit(1)
            PriceTag(price: gift.price)
            if let left, let limit = gift.limit {
                Text(left == 0 ? settings.t("sold_out") : "\(left)/\(limit)")
                    .font(.roboto(10))
                    .foregroundStyle(left == 0 ? p.danger : p.muted)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(p.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))
        .overlay(alignment: .topTrailing) {
            if gift.isLimited {
                Text(settings.t("limited"))
                    .font(.roboto(9, .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Tokens.Gradient.logo, in: Capsule())
                    .padding(6)
            }
        }
        .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous).stroke(p.border, lineWidth: 1))
    }
}

private struct PriceTag: View {
    let price: Int
    @Environment(\.palette) private var p

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "star.fill").font(.system(size: 10)).foregroundStyle(Tokens.Brand.gold)
            Text("\(price)").font(.roboto(12, .medium)).foregroundStyle(p.text)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(p.bg, in: Capsule())
    }
}

/// One collection: animated card, buy button, then every model it can roll with its rarity.
private struct CollectionShowcase: View {
    let gift: GiftDefinition
    var onBuy: () -> Void
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.palette) private var p

    var body: some View {
        let collection = NFTCollections.collection(for: gift.id) ?? NFTCollections.fallback
        let left = GiftStock.remaining(gift)
        VStack(spacing: 14) {
            GiftArtwork(gift: gift, size: 200, animated: true)
            Text(gift.title)
                .font(.roboto(22, .bold))
                .foregroundStyle(p.text)
            Text(String(format: settings.t("gift_collection_counts"), collection.models.count,
                        collection.backdrops.count, collection.patterns.count))
                .font(.roboto(13))
                .foregroundStyle(p.muted)
            if let left, let limit = gift.limit {
                Text(left == 0 ? settings.t("sold_out") : "\(left)/\(limit)")
                    .font(.roboto(12))
                    .foregroundStyle(left == 0 ? p.danger : p.muted)
            }
            PrimaryButton(title: String(format: settings.t("send_for_stars"), gift.price)) {
                Haptics.selection()
                onBuy()
            }
            .disabled(left == 0)
            SectionLabel(text: settings.t("gift_collection_models"))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(collection.models) { model in
                    VStack(spacing: 2) {
                        NFTThumbImage(file: model.file, size: 56)
                        Text(model.name)
                            .font(.roboto(10))
                            .foregroundStyle(p.text)
                            .lineLimit(1)
                        Text(NFTAssets.rarity(model.rarityPermille))
                            .font(.roboto(9, .medium))
                            .foregroundStyle(p.accent)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(p.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
        .onAppear { collection.prewarmRoulette() }
    }
}

private struct SendGiftSheet: View {
    let me: Account
    let gift: GiftDefinition
    let presetRecipientID: UUID?
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var toasts: ToastCenter
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var p
    @State private var recipientID: UUID?
    @State private var note = ""

    var body: some View {
        let people = session.allAccounts()
        VStack(spacing: 0) {
            SheetHeader(title: gift.title, cancel: settings.t("cancel")) { dismiss() }
            ScrollView {
                VStack(spacing: 12) {
                    GiftArtwork(gift: gift, size: 110, animated: true)
                        .padding(.top, 10)
                    HStack(spacing: 4) {
                        Image(systemName: "star.fill").foregroundStyle(Tokens.Brand.gold)
                        Text("\(gift.price)").font(.roboto(16, .bold)).foregroundStyle(p.text)
                    }
                    SectionLabel(text: settings.t("recipient"))
                    VStack(spacing: 0) {
                        ForEach(people) { acc in
                            Button { recipientID = acc.id } label: {
                                HStack {
                                    PersonRow(account: acc)
                                    Image(systemName: recipientID == acc.id ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 22))
                                        .foregroundStyle(recipientID == acc.id ? p.accent : p.border)
                                        .padding(.trailing, 15)
                                }
                            }
                            .buttonStyle(RowPressStyle())
                        }
                    }
                    .background(p.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.row))
                    ThemedField(placeholder: settings.t("gift_note"), text: $note, axis: .vertical)
                    PrimaryButton(title: String(format: settings.t("send_for_stars"), gift.price)) { send() }
                }
                .padding(16)
            }
        }
        .background(p.bg.ignoresSafeArea())
        .presentationDetents([.large])
        .onAppear { recipientID = presetRecipientID ?? recipientID }
    }

    private func send() {
        guard let id = recipientID, let recipient = session.account(id: id) else {
            toasts.show(settings.t("choose_recipient"), .error)
            return
        }
        do {
            try GiftService(context: context).send(gift, from: me, to: recipient, note: note)
            toasts.show(settings.t("gift_sent"), .success)
            dismiss()
        } catch let e as GiftError {
            toasts.show(settings.t(e.key), .error)
        } catch {
            toasts.show(settings.t("save_failed"), .error)
        }
    }
}

struct MyGiftsView: View {
    let me: Account
    @Query private var gifts: [OwnedGift]
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var router: Router
    @Environment(\.palette) private var p

    init(me: Account) {
        self.me = me
        let id = me.id
        _gifts = Query(filter: #Predicate<OwnedGift> { $0.ownerID == id }, sort: [SortDescriptor(\OwnedGift.createdAt, order: .reverse)])
    }

    var body: some View {
        Button { router.open(.giftShop(nil)) } label: {
            SettingsRow(icon: "gift", title: settings.t("send_gift")) { Chevron() }
        }
        .buttonStyle(.plain)
        if gifts.isEmpty {
            Text(settings.t("no_gifts"))
                .font(.roboto(14))
                .foregroundStyle(p.muted)
                .padding(.top, 30)
        } else {
            GiftGrid(gifts: gifts, me: me)
        }
    }
}

struct GiftGrid: View {
    let gifts: [OwnedGift]
    let me: Account
    @State private var opened: OwnedGift?
    @Environment(\.palette) private var p

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
            ForEach(gifts) { owned in
                if let def = GiftCatalog.find(owned.catalogID) {
                    Button { opened = owned } label: {
                        VStack(spacing: 4) {
                            if owned.isNFT {
                                GiftArtwork(gift: def, nft: owned.nftLook, size: 56)
                            } else {
                                // Not upgraded yet: just the transparent model, no tile (as in Telegram).
                                NFTThumbImage(file: owned.modelFile, size: 56)
                            }
                            Text(owned.senderName).font(.roboto(11)).foregroundStyle(p.muted).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(p.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))
                        .overlay(alignment: .topTrailing) {
                            if owned.isPinned {
                                Image(systemName: "pin.fill").font(.system(size: 10)).foregroundStyle(p.accent).padding(6)
                            }
                        }
                    }
                    .buttonStyle(PressableStyle())
                }
            }
        }
        .floatingCover(item: $opened) { owned in GiftDetailSheet(owned: owned, me: me) }
    }
}

/// Every gift is a real collection gift, so all of them open the Telegram-style card.
struct GiftDetailSheet: View {
    let owned: OwnedGift
    let me: Account

    var body: some View {
        GiftCardSheet(owned: owned, me: me)
    }
}
