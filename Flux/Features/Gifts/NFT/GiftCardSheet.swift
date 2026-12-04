import SwiftUI
import SwiftData
import UIKit

/// Telegram-style gift card: ~85% bottom sheet with a backdrop hero, glass actions and an info table.
/// The upgrade roulette runs in place, inside the hero and the table.
struct GiftCardSheet: View {
    let owned: OwnedGift
    let me: Account
    @StateObject private var vm: GiftUpgradeViewModel
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var toasts: ToastCenter
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var p
    @State private var showTransfer = false
    @State private var confirmSell = false
    @State private var showValueInfo = false
    @State private var errorText: String?

    init(owned: OwnedGift, me: Account) {
        self.owned = owned
        self.me = me
        _vm = StateObject(wrappedValue: GiftUpgradeViewModel(owned: owned))
    }

    private var catalog: NFTCollection { owned.collection }
    private var def: GiftDefinition? { GiftCatalog.find(owned.catalogID) }
    private var isMine: Bool { owned.ownerID == me.id }
    private var canUpgrade: Bool { isMine && def != nil && owned.nftModel == nil }

    var body: some View {
        ZStack(alignment: .top) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    hero
                    details
                        .padding(.horizontal, 16)
                        .padding(.top, 16)
                        .padding(.bottom, 28)
                }
            }
            .scrollDisabled(vm.isSpinning)
            .scrollBounceBehavior(.basedOnSize)

            if vm.showBanner {
                banner
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            ConfettiEmitter(trigger: vm.confetti, colors: confettiColors)
                .allowsHitTesting(false)
                .ignoresSafeArea()
        }
        .background(p.bg)
        .presentationDetents([.fraction(0.85)])
        .presentationCornerRadius(40)
        .presentationDragIndicator(.hidden)
        .presentationBackground(p.bg)
        .interactiveDismissDisabled(vm.isSpinning)
        .onAppear {
            catalog.prewarmRoulette()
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

    private var hero: some View {
        ZStack(alignment: .top) {
            NFTHero(modelFile: vm.modelFile, backdrop: vm.backdrop, pattern: vm.pattern,
                    animateModel: vm.animateModel, modelScale: 0.42, centerOffset: -78)
            VStack(spacing: 0) {
                HStack {
                    GlassCircleButton(systemName: "xmark") { dismiss() }
                        .disabled(vm.isSpinning)
                        .opacity(vm.isSpinning ? 0.45 : 1)
                    Spacer()
                    moreMenu
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                Spacer(minLength: 0)
                titleBlock
                    .padding(.horizontal, 16)
                    .padding(.bottom, 14)
                actionRow
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
            }
        }
        .frame(height: 430)
        .clipped()
    }

    private var numberSuffix: String {
        guard vm.phase == .finished, let n = vm.number else { return "" }
        return " #" + NFTStats.grouped(n)
    }

    private var modelLine: String {
        vm.model?.name ?? settings.t("nft_collectible")
    }

    private var titleBlock: some View {
        VStack(spacing: 4) {
            (Text(catalog.giftName) + Text(numberSuffix).foregroundStyle(Color.white.opacity(0.55)))
                .font(.roboto(26, .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            SlotValue(key: modelLine, title: modelLine, color: vm.backdrop.textColor,
                      font: .roboto(15, .medium), alignment: .center, height: 22)
                .frame(maxWidth: 280)
        }
        .shadow(color: .black.opacity(0.22), radius: 6, y: 1)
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
        .disabled(vm.isSpinning || !isMine)
        .opacity(vm.isSpinning ? 0.5 : 1)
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
                    UIPasteboard.general.string = "\(catalog.giftName) #\(n)"
                    Haptics.success()
                } label: {
                    Label(settings.t("gift_copy_name"), systemImage: "doc.on.doc")
                }
            }
        } label: {
            GlassCircleLabel(systemName: "ellipsis")
        }
        .disabled(vm.isSpinning || !isMine)
        .opacity(vm.isSpinning ? 0.45 : 1)
    }

    // MARK: Details

    private var details: some View {
        VStack(spacing: 14) {
            infoTable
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
            if let errorText {
                Text(errorText)
                    .font(.roboto(13))
                    .foregroundStyle(p.danger)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private var infoTable: some View {
        VStack(spacing: 0) {
            InfoRow(label: settings.t("nft_owner")) { ownerView }
            divider
            InfoRow(label: settings.t("nft_model")) { modelSlot }
            divider
            InfoRow(label: settings.t("nft_symbol")) { patternSlot }
            divider
            InfoRow(label: settings.t("nft_backdrop")) { backdropSlot }
            divider
            InfoRow(label: settings.t("nft_availability")) {
                Text(availability)
                    .font(.roboto(15, .medium))
                    .foregroundStyle(p.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            divider
            InfoRow(label: settings.t("nft_value")) {
                HStack(spacing: 8) {
                    Text(valueText)
                        .font(.roboto(15, .medium))
                        .foregroundStyle(p.text)
                        .lineLimit(1)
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
    }

    @ViewBuilder
    private var modelSlot: some View {
        if let model = vm.model {
            SlotValue(key: model.name, title: model.name,
                      rarity: vm.phase == .model ? nil : NFTAssets.rarity(model.rarityPermille))
        } else {
            SlotValue(key: "random", title: settings.t("nft_random"), muted: true)
        }
    }

    @ViewBuilder
    private var patternSlot: some View {
        if vm.patternRevealed {
            SlotValue(key: vm.pattern.name, title: vm.pattern.name,
                      rarity: vm.phase == .pattern ? nil : NFTAssets.rarity(vm.pattern.rarityPermille))
        } else {
            SlotValue(key: "random", title: settings.t("nft_random"), muted: true)
        }
    }

    @ViewBuilder
    private var backdropSlot: some View {
        if vm.backdropRevealed {
            SlotValue(key: vm.backdrop.name, title: vm.backdrop.name,
                      rarity: vm.phase == .backdrop ? nil : NFTAssets.rarity(vm.backdrop.rarityPermille))
        } else {
            SlotValue(key: "random", title: settings.t("nft_random"), muted: true)
        }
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

    private var valueText: String {
        if vm.phase == .finished, let value = owned.nftValue { return NFTStats.uah(value) }
        return NFTStats.uah(Double(def?.price ?? 0) * NFTStats.uahPerStar)
    }

    @ViewBuilder
    private var mainButton: some View {
        if vm.isSpinning {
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

    private var banner: some View {
        HStack(spacing: 12) {
            if let image = NFTAssets.shared.thumbnail(vm.modelFile) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 40, height: 40)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(String(format: settings.t("nft_upgraded_title"), catalog.giftName))
                    .font(.roboto(15, .bold))
                    .foregroundStyle(.white)
                Text(vm.number.map { "\(catalog.giftName) #" + NFTStats.grouped($0) } ?? "")
                    .font(.roboto(13))
                    .foregroundStyle(Color.white.opacity(0.7))
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Color(hex: 0x111827, opacity: 0.94), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(.horizontal, 16)
        .padding(.top, 70)
    }

    private var confettiColors: [UIColor] {
        [UIColor(vm.backdrop.centerColor), UIColor(vm.backdrop.edgeColor), UIColor(Tokens.Brand.gold),
         .white, UIColor(p.accent), UIColor(Color(hex: 0xF472B6))]
    }

    // MARK: Actions

    private func startUpgrade() {
        errorText = nil
        do {
            let service = GiftService(context: context)
            guard let look = try service.upgrade(owned, payer: me), let number = owned.nftNumber else { return }
            NFTAssets.shared.prewarmAnimation(look.model.file)
            Haptics.medium()
            vm.run(to: look, number: number)
        } catch let error as GiftError {
            Haptics.error()
            errorText = settings.t(error.key)
        } catch {
            Haptics.error()
            errorText = settings.t("save_failed")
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
