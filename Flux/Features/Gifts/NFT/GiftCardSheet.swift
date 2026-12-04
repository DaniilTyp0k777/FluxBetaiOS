import SwiftUI
import SwiftData
import UIKit

/// Telegram-style gift card: ~85% bottom sheet with a backdrop hero, glass actions and an info table.
/// The upgrade roulette runs in place. The sheet body itself only reads `vm.phase`; the hero art,
/// the title line and the Model / Symbol / Backdrop values are separate views that observe just
/// their own property, so a roulette tick never rebuilds the whole sheet. Scrolling, swipe-down and
/// the close button stay live during the animation.
struct GiftCardSheet: View {
    let owned: OwnedGift
    let me: Account
    @State private var vm: GiftUpgradeViewModel
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var toasts: ToastCenter
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var p
    @State private var showTransfer = false
    @State private var confirmSell = false
    @State private var showValueInfo = false
    @State private var preparing = false
    @State private var errorText: String?

    init(owned: OwnedGift, me: Account) {
        self.owned = owned
        self.me = me
        _vm = State(initialValue: GiftUpgradeViewModel(owned: owned))
    }

    private var collection: NFTCollection { owned.collection }
    private var def: GiftDefinition? { GiftCatalog.find(owned.catalogID) }
    private var isMine: Bool { owned.ownerID == me.id }
    private var canUpgrade: Bool { isMine && def != nil && owned.nftModel == nil }

    var body: some View {
        let hideChrome = vm.isSpinning
        ZStack(alignment: .top) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    hero(hideChrome: hideChrome)
                    details(hideChrome: hideChrome)
                        .padding(.horizontal, 16)
                        .padding(.top, 16)
                        .padding(.bottom, 28)
                }
            }
            .scrollBounceBehavior(.basedOnSize)

            UpgradeBanner(vm: vm, giftName: collection.giftName,
                          titleFormat: settings.t("nft_upgraded_title"))
                .allowsHitTesting(false)

            ConfettiLayer(vm: vm, accent: p.accent)
                .allowsHitTesting(false)
                .ignoresSafeArea()
        }
        .background(p.bg)
        .presentationDetents([.fraction(0.85)])
        .presentationCornerRadius(40)
        .presentationDragIndicator(.hidden)
        .presentationBackground(p.bg)
        .onAppear {
            collection.prewarmRoulette()
            if let file = owned.nftLook?.model.file { NFTAssets.shared.prewarmAnimation(file) }
            GiftService(context: context).ensureStats(owned)
        }
        .onDisappear { vm.cancel() }
        .sheet(isPresented: $showTransfer) {
            GiftTransferSheet(owned: owned, me: me) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { dismiss() }
            }
        }
        .confirmationDialog(String(format: settings.t("gift_sell_confirm"), GiftService(context: context).sellPrice(owned)),
                            isPresented: $confirmSell, titleVisibility: .visible) {
            Button(settings.t("gift_sell"), role: .destructive) { sell() }
            Button(settings.t("cancel"), role: .cancel) {}
        }
        .alert(settings.t("nft_value"), isPresented: $showValueInfo) {
            Button(settings.t("nft_ok"), role: .cancel) {}
        } message: {
            Text(settings.t("nft_value_info"))
        }
    }

    // MARK: Hero

    private func hero(hideChrome: Bool) -> some View {
        ZStack(alignment: .top) {
            HeroArt(vm: vm)
            VStack(spacing: 0) {
                HStack {
                    GlassCircleButton(systemName: "xmark") { dismiss() }
                    Spacer()
                    moreMenu
                        .opacity(hideChrome ? 0 : 1)
                        .allowsHitTesting(!hideChrome)
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                Spacer(minLength: 0)
                HeroTitle(vm: vm, giftName: collection.giftName, fallback: settings.t("nft_collectible"))
                    .padding(.horizontal, 16)
                    .padding(.bottom, 14)
                actionRow
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                    .opacity(hideChrome ? 0 : 1)
                    .allowsHitTesting(!hideChrome)
            }
        }
        .frame(height: 430)
        .clipped()
        .animation(.easeInOut(duration: 0.3), value: hideChrome)
    }

    private var actionRow: some View {
        GlassGroup(spacing: 10) {
            HStack(spacing: 10) {
                GlassActionButton(icon: "arrowshape.turn.up.right.fill", title: settings.t("gift_transfer")) {
                    showTransfer = true
                }
                GlassActionButton(icon: owned.isWorn ? "crown.fill" : "crown",
                                  title: settings.t(owned.isWorn ? "gift_take_off" : "gift_wear")) {
                    toggleWear()
                }
                GlassActionButton(icon: "tag.fill", title: settings.t("gift_sell")) {
                    confirmSell = true
                }
            }
        }
        .disabled(!isMine || preparing)
    }

    private var moreMenu: some View {
        Menu {
            Button {
                GiftService(context: context).togglePin(owned)
                Haptics.selection()
            } label: {
                Label(settings.t(owned.isPinned ? "unpin_from_profile" : "pin_to_profile"),
                      systemImage: owned.isPinned ? "pin.slash" : "pin")
            }
            Button {
                toggleHidden()
            } label: {
                Label(settings.t(owned.isHidden ? "gift_show" : "gift_hide"),
                      systemImage: owned.isHidden ? "eye" : "eye.slash")
            }
            if let n = owned.nftNumber {
                Button {
                    UIPasteboard.general.string = "\(collection.giftName) #\(n)"
                    Haptics.success()
                } label: {
                    Label(settings.t("gift_copy_name"), systemImage: "doc.on.doc")
                }
            }
        } label: {
            GlassCircleLabel(systemName: "ellipsis")
        }
        .disabled(!isMine || preparing)
    }

    // MARK: Details

    private func details(hideChrome: Bool) -> some View {
        VStack(spacing: 14) {
            infoTable
            VStack(spacing: 14) {
                if isMine {
                    HStack(spacing: 4) {
                        Text(settings.t(owned.isHidden ? "gift_hidden_in_profile" : "gift_visible_in_profile"))
                            .foregroundStyle(p.muted)
                        Button(settings.t(owned.isHidden ? "gift_show" : "gift_hide")) { toggleHidden() }
                            .foregroundStyle(p.accent)
                    }
                    .font(.roboto(13))
                    .frame(maxWidth: .infinity)
                }
                mainButton
            }
            .opacity(hideChrome ? 0 : 1)
            .allowsHitTesting(!hideChrome)
            if let errorText {
                Text(errorText)
                    .font(.roboto(13))
                    .foregroundStyle(p.danger)
                    .multilineTextAlignment(.center)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: hideChrome)
    }

    private var infoTable: some View {
        let random = settings.t("nft_random")
        return VStack(spacing: 0) {
            InfoRow(label: settings.t("nft_owner")) { ownerView }
            divider
            InfoRow(label: settings.t("nft_model")) { ModelValue(vm: vm, random: random) }
            divider
            InfoRow(label: settings.t("nft_symbol")) { PatternValue(vm: vm, random: random) }
            divider
            InfoRow(label: settings.t("nft_backdrop")) { BackdropValue(vm: vm, random: random) }
            divider
            InfoRow(label: settings.t("nft_availability")) {
                Text(availability)
                    .font(.roboto(15, .medium))
                    .monospacedDigit()
                    .foregroundStyle(p.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, minHeight: 26, maxHeight: 26, alignment: .leading)
            }
            divider
            InfoRow(label: settings.t("nft_value")) {
                HStack(spacing: 8) {
                    StarAmount(value: valueStars)
                    Button {
                        showValueInfo = true
                    } label: {
                        Text(settings.t("nft_more"))
                            .font(.roboto(11, .medium))
                            .foregroundStyle(p.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(p.accent.opacity(0.16), in: Capsule())
                    }
                    .buttonStyle(PressableStyle())
                    Spacer(minLength: 0)
                }
                .frame(height: 26)
            }
        }
        .background(p.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(p.border, lineWidth: 1))
    }

    private var divider: some View {
        Rectangle().fill(p.border.opacity(0.7)).frame(height: 0.5).padding(.leading, 14)
    }

    private var ownerView: some View {
        let owner = session.account(id: owned.ownerID)
        let name = owned.nftOwnerName ?? owner?.name ?? me.name
        return HStack(spacing: 8) {
            AvatarView(title: name, data: owner?.avatarData, cacheKey: owner?.id.uuidString ?? name, size: 24)
            Text(name)
                .font(.roboto(15, .medium))
                .foregroundStyle(p.accent)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .frame(height: 26)
    }

    private var availability: String {
        if vm.phase == .finished, let issued = owned.nftIssued, let total = owned.nftTotal {
            return String(format: settings.t("nft_issued_fmt"), NFTStats.grouped(issued), NFTStats.grouped(total))
        }
        if let def, let limit = def.limit {
            return String(format: settings.t("nft_issued_fmt"), NFTStats.grouped(GiftStock.sold(def)),
                          NFTStats.grouped(limit))
        }
        return "—"
    }

    private var valueStars: Int {
        if vm.phase == .finished, let value = owned.nftValueStars { return value }
        return def?.price ?? 0
    }

    @ViewBuilder
    private var mainButton: some View {
        if preparing {
            PrimaryButton(title: settings.t("nft_upgrading"), busy: true) {}
        } else if canUpgrade && vm.phase == .idle {
            PrimaryButton(title: String(format: settings.t("nft_upgrade_for"), GiftCatalog.upgradePrice)) {
                startUpgrade()
            }
            Button(settings.t("nft_ok")) { dismiss() }
                .font(.roboto(16, .medium))
                .foregroundStyle(p.accent)
                .frame(maxWidth: .infinity, minHeight: 40)
        } else {
            PrimaryButton(title: settings.t("nft_ok")) { dismiss() }
        }
    }

    // MARK: Actions

    /// Roll + save (quick, before anything animates), then decode everything the roulette needs in
    /// the background, then start the animation.
    private func startUpgrade() {
        errorText = nil
        let look: NFTLook
        do {
            guard let rolled = try GiftService(context: context).upgrade(owned, payer: me) else { return }
            look = rolled
        } catch let error as GiftError {
            Haptics.error()
            errorText = settings.t(error.key)
            return
        } catch {
            Haptics.error()
            errorText = settings.t("save_failed")
            return
        }
        guard let number = owned.nftNumber else { return }
        preparing = true
        Haptics.medium()
        let collection = collection
        Task {
            await NFTAssets.shared.prepare(collection: collection, result: look)
            preparing = false
            vm.run(to: look, number: number)
        }
    }

    private func toggleWear() {
        guard owned.isNFT else {
            Haptics.error()
            errorText = settings.t("gift_wear_need_upgrade")
            return
        }
        errorText = nil
        GiftService(context: context).toggleWorn(owned)
        Haptics.selection()
    }

    private func toggleHidden() {
        GiftService(context: context).toggleHidden(owned)
        Haptics.selection()
    }

    private func sell() {
        let service = GiftService(context: context)
        let stars = service.sellPrice(owned)
        let target = owned
        let owner = me
        dismiss()
        // Delete after the sheet is gone so no view reads a deleted model.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            service.sell(target, owner: owner)
            toasts.show(String(format: settings.t("gift_sold"), stars), .success)
        }
    }
}

// MARK: - Isolated roulette views (each observes only what it shows)

private struct HeroArt: View {
    let vm: GiftUpgradeViewModel

    var body: some View {
        NFTHero(modelFile: vm.modelFile, backdrop: vm.backdrop, pattern: vm.pattern,
                animateModel: vm.animateModel, modelScale: 0.46, centerOffset: -42)
    }
}

private struct HeroTitle: View {
    let vm: GiftUpgradeViewModel
    let giftName: String
    let fallback: String

    var body: some View {
        let suffix = vm.phase == .finished ? (vm.number.map { " #" + NFTStats.grouped($0) } ?? "") : ""
        let line = vm.model?.name ?? fallback
        VStack(spacing: 4) {
            (Text(giftName) + Text(suffix).foregroundStyle(Color.white.opacity(0.55)))
                .font(.roboto(26, .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(height: 32)
            SlotValue(key: line, title: line, color: vm.backdrop.textColor,
                      font: .roboto(15, .medium), alignment: .center, height: 22)
                .frame(maxWidth: 280)
        }
        .shadow(color: .black.opacity(0.22), radius: 6, y: 1)
    }
}

private struct ModelValue: View {
    let vm: GiftUpgradeViewModel
    let random: String

    var body: some View {
        if let model = vm.model {
            SlotValue(key: model.name, title: model.name, rarity: NFTAssets.rarity(model.rarityPermille),
                      showsRarity: vm.phase != .model)
        } else {
            SlotValue(key: "random", title: random, rarity: "", showsRarity: false, muted: true)
        }
    }
}

private struct PatternValue: View {
    let vm: GiftUpgradeViewModel
    let random: String

    var body: some View {
        if vm.patternRevealed {
            SlotValue(key: vm.pattern.name, title: vm.pattern.name,
                      rarity: NFTAssets.rarity(vm.pattern.rarityPermille), showsRarity: vm.phase != .pattern)
        } else {
            SlotValue(key: "random", title: random, rarity: "", showsRarity: false, muted: true)
        }
    }
}

private struct BackdropValue: View {
    let vm: GiftUpgradeViewModel
    let random: String

    var body: some View {
        if vm.backdropRevealed {
            SlotValue(key: vm.backdrop.name, title: vm.backdrop.name,
                      rarity: NFTAssets.rarity(vm.backdrop.rarityPermille), showsRarity: vm.phase != .backdrop)
        } else {
            SlotValue(key: "random", title: random, rarity: "", showsRarity: false, muted: true)
        }
    }
}

private struct UpgradeBanner: View {
    let vm: GiftUpgradeViewModel
    let giftName: String
    let titleFormat: String

    var body: some View {
        ZStack {
            if vm.showBanner {
                HStack(spacing: 12) {
                    NFTThumbImage(file: vm.modelFile, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(format: titleFormat, giftName))
                            .font(.roboto(15, .bold))
                            .foregroundStyle(.white)
                        Text(vm.number.map { "\(giftName) #" + NFTStats.grouped($0) } ?? "")
                            .font(.roboto(13))
                            .foregroundStyle(Color.white.opacity(0.7))
                    }
                    Spacer(minLength: 0)
                }
                .padding(12)
                .background(Color(hex: 0x111827, opacity: 0.94),
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(.horizontal, 16)
                .padding(.top, 70)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }
}

/// Reads only the confetti trigger and the landed backdrop (set seconds before the burst), so the
/// emitter cells are built ahead of time.
private struct ConfettiLayer: View {
    let vm: GiftUpgradeViewModel
    let accent: Color

    var body: some View {
        let backdrop = vm.confettiBackdrop
        let colors: [UIColor] = [
            backdrop.map { NFTAssets.uiColor($0.center) } ?? .white,
            backdrop.map { NFTAssets.uiColor($0.edge) } ?? UIColor(accent),
            UIColor(Tokens.Brand.gold), .white, UIColor(accent), UIColor(Color(hex: 0xF472B6)),
        ]
        ConfettiEmitter(trigger: vm.confetti, colors: colors)
    }
}

private struct InfoRow<Value: View>: View {
    let label: String
    @ViewBuilder var value: Value
    @Environment(\.palette) private var p

    var body: some View {
        HStack(spacing: 12) {
            Text(label)
                .font(.roboto(14))
                .foregroundStyle(p.muted)
                .frame(width: 104, alignment: .leading)
            value
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }
}

/// Pick another account on this device to hand the gift to.
struct GiftTransferSheet: View {
    let owned: OwnedGift
    let me: Account
    var onDone: () -> Void
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var toasts: ToastCenter
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var p

    var body: some View {
        let people = session.allAccounts().filter { $0.id != me.id }
        VStack(spacing: 0) {
            SheetHeader(title: settings.t("gift_transfer_to"), cancel: settings.t("cancel")) { dismiss() }
            if people.isEmpty {
                Text(settings.t("gift_transfer_nobody"))
                    .font(.roboto(14))
                    .foregroundStyle(p.muted)
                    .multilineTextAlignment(.center)
                    .padding(30)
                Spacer()
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(people) { account in
                            Button {
                                transfer(to: account)
                            } label: {
                                PersonRow(account: account)
                            }
                            .buttonStyle(RowPressStyle())
                        }
                    }
                    .background(p.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))
                    .padding(16)
                }
            }
        }
        .background(p.bg.ignoresSafeArea())
        .presentationDetents([.medium, .large])
    }

    private func transfer(to account: Account) {
        GiftService(context: context).transfer(owned, from: me, to: account)
        Haptics.success()
        toasts.show(settings.t("gift_transferred"), .success)
        dismiss()
        onDone()
    }
}
