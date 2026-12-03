import SwiftUI
import SwiftData

/// Gift shop: catalog grid with prices and limited stock, then a send sheet.
struct GiftShopView: View {
    let me: Account
    let presetRecipientID: UUID?
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var router: Router
    @Environment(\.palette) private var p
    @State private var selected: GiftDefinition?

    var body: some View {
        VStack(spacing: 0) {
            FluxHeader(title: settings.t("send_gift"), onBack: { router.back() }) {
                HStack(spacing: 4) {
                    Image(systemName: "star.fill").foregroundStyle(Tokens.Brand.gold)
                    Text("\(me.stars)").font(.roboto(14, .medium)).foregroundStyle(p.text)
                }
                .padding(.trailing, 8)
            }
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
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
        .background(p.bg.ignoresSafeArea())
        .sheet(item: $selected) { gift in
            SendGiftSheet(me: me, gift: gift, presetRecipientID: presetRecipientID)
        }
    }
}

private struct GiftCard: View {
    let gift: GiftDefinition
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.palette) private var p

    var body: some View {
        let left = GiftStock.remaining(gift)
        VStack(spacing: 6) {
            GiftArtwork(gift: gift, size: 58)
                .frame(height: 64)
            Text(gift.title)
                .font(.roboto(13, .medium))
                .foregroundStyle(p.text)
                .lineLimit(1)
            HStack(spacing: 3) {
                Image(systemName: "star.fill").font(.system(size: 10)).foregroundStyle(Tokens.Brand.gold)
                Text("\(gift.price)").font(.roboto(12, .medium)).foregroundStyle(p.text)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(p.bg, in: Capsule())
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
                    GiftArtwork(gift: gift, size: 110)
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
                            GiftArtwork(gift: def, variant: owned.variant, nft: owned.nftLook, size: 56)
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
        .sheet(item: $opened) { owned in GiftDetailSheet(owned: owned, me: me) }
    }
}

/// renderGiftViewModal + pin menu + upgrade modal.
private struct GiftDetailSheet: View {
    let owned: OwnedGift
    let me: Account
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var toasts: ToastCenter
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var p
    @State private var spin = false
    @State private var showUpgrade = false

    var body: some View {
        let def = GiftCatalog.find(owned.catalogID)
        let service = GiftService(context: context)
        ScrollView {
            VStack(spacing: 12) {
                if let def {
                    if def.nft {
                        nftHeader
                    } else {
                        GiftArtwork(gift: def, variant: owned.variant, size: 140)
                            .rotation3DEffect(.degrees(spin ? 360 : 0), axis: (x: 0, y: 1, z: 0))
                            .padding(.top, 24)
                        Text(def.title + (owned.serial > 0 ? " #\(owned.serial)" : ""))
                            .font(.roboto(22, .bold))
                            .foregroundStyle(p.text)
                    }
                    Text(String(format: settings.t("gift_from"), owned.senderName))
                        .font(.roboto(14))
                        .foregroundStyle(p.muted)
                    if !owned.note.isEmpty {
                        Text(owned.note).font(.roboto(14)).foregroundStyle(p.text).multilineTextAlignment(.center)
                    }
                    if def.nft, let look = owned.nftLook {
                        NFTInfoTable(items: nftItems(look, def: def))
                    }
                    VStack(spacing: 8) {
                        Button {
                            service.togglePin(owned)
                            Haptics.selection()
                        } label: {
                            SettingsRow(icon: owned.isPinned ? "pin.slash" : "pin",
                                        title: settings.t(owned.isPinned ? "unpin_from_profile" : "pin_to_profile"))
                        }
                        .buttonStyle(.plain)
                        if def.isUpgradable && (def.nft ? owned.nftModel == nil : owned.variant == nil) {
                            Button {
                                if def.nft {
                                    Haptics.selection()
                                    showUpgrade = true
                                } else {
                                    do {
                                        try service.upgrade(owned, payer: me)
                                        withAnimation(.spring(response: 0.8, dampingFraction: 0.7)) { spin.toggle() }
                                        toasts.show(settings.t("gift_upgraded"), .success)
                                    } catch let e as GiftError {
                                        toasts.show(settings.t(e.key), .error)
                                    } catch {}
                                }
                            } label: {
                                SettingsRow(icon: "wand.and.stars", title: settings.t("upgrade_gift"),
                                            subtitle: "\(GiftCatalog.upgradePrice) ★")
                            }
                            .buttonStyle(.plain)
                        }
                        if !owned.isNFT {
                            Button {
                                service.convertToStars(owned, owner: me)
                                toasts.show(settings.t("gift_converted"), .success)
                                dismiss()
                            } label: {
                                SettingsRow(icon: "star", title: settings.t("convert_to_stars"),
                                            subtitle: "+\(max(1, def.price * 85 / 100)) ★", iconTint: Tokens.Brand.gold)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 8)
                }
            }
            .padding(16)
        }
        .background(p.bg.ignoresSafeArea())
        .presentationDetents(def?.nft == true ? Set<PresentationDetent>([.large]) : Set<PresentationDetent>([.medium, .large]))
        .presentationDragIndicator(.visible)
        .fullScreenCover(isPresented: $showUpgrade) {
            GiftUpgradeView(owned: owned, me: me)
                .environment(\.palette, p)
        }
    }

    private var nftHeader: some View {
        let catalog = PlushPepe.shared
        let look = owned.nftLook
        let backdrop = look?.backdrop ?? catalog.defaultBackdrop
        return NFTHero(modelFile: look?.model.file ?? catalog.originalFile,
                       backdrop: backdrop,
                       pattern: look?.pattern ?? catalog.defaultPattern,
                       animateModel: true, modelScale: 0.55, modelOffset: -14)
            .frame(height: 260)
            .overlay(alignment: .bottom) {
                VStack(spacing: 2) {
                    Text(catalog.giftName).font(.roboto(20, .bold)).foregroundStyle(.white)
                    Text(owned.nftNumber.map { "#\($0)" } ?? settings.t("nft_collectible"))
                        .font(.roboto(13, .medium))
                        .foregroundStyle(backdrop.textColor)
                }
                .shadow(color: .black.opacity(0.25), radius: 6, y: 1)
                .padding(.bottom, 14)
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(.top, 12)
    }

    private func nftItems(_ look: NFTLook, def: GiftDefinition) -> [NFTInfoItem] {
        [
            NFTInfoItem(id: "owner", label: settings.t("nft_owner"), key: "owner", value: owned.nftOwnerName ?? me.name),
            NFTInfoItem(id: "model", label: settings.t("nft_model"), key: look.model.name, value: look.model.name,
                        rarity: PlushPepe.rarity(look.model.rarityPermille)),
            NFTInfoItem(id: "backdrop", label: settings.t("nft_backdrop"), key: look.backdrop.name, value: look.backdrop.name,
                        rarity: PlushPepe.rarity(look.backdrop.rarityPermille)),
            NFTInfoItem(id: "pattern", label: settings.t("nft_symbol"), key: look.pattern.name, value: look.pattern.name,
                        rarity: PlushPepe.rarity(look.pattern.rarityPermille)),
            NFTInfoItem(id: "value", label: settings.t("nft_value"), key: "value",
                        value: "\(def.price + GiftCatalog.upgradePrice) ★"),
        ]
    }
}
