import SwiftUI
import SwiftData
import UIKit

/// Telegram-style gift card, shown as a floating card (see FloatingCover). Two layouts share one
/// view tree: full (actions, owner, availability, footer, button) and compact (upgrade window).
/// Nothing is inserted or removed with `if` when switching: the optional blocks always exist and
/// only their height (one spring for the whole card) and opacity (short cascade) animate, so the
/// layout never jumps and system highlight layers stay attached to their buttons.
struct GiftCardSheet: View {
    let owned: OwnedGift
    let me: Account
    @State private var vm: GiftUpgradeViewModel
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var toasts: ToastCenter
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.floatingClose) private var floatingClose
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
    private static let cardShape = RoundedRectangle(cornerRadius: 38, style: .continuous)

    var body: some View {
        let compact = vm.compact || preparing
        let plain = vm.isPlain
        GeometryReader { geo in
            let layout = CardLayout(available: geo.size.height, compact: compact, mine: isMine)
            ZStack(alignment: .top) {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    cardBody(layout: layout, compact: compact, plain: plain)
                        .padding(.horizontal, 10)
                        .padding(.bottom, 8)
                }
                UpgradeBanner(vm: vm, giftName: collection.giftName, titleFormat: settings.t("nft_upgraded_title"))
                    .padding(.top, 6)
                    .allowsHitTesting(false)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .background { FireworksTrigger(vm: vm, token: owned.id.uuidString, accent: p.accent) }
        .animation(.spring(response: 0.5, dampingFraction: 0.88), value: compact)
        // No system hover / focus platters (they showed as blue rectangles that stayed behind when
        // the layout changed).
        .hoverEffectDisabled()
        .focusEffectDisabled()
        .onAppear {
            collection.prewarmRoulette()
            if let file = owned.nftLook?.model.file { NFTAssets.shared.prewarmAnimation(file) }
            GiftService(context: context).ensureStats(owned)
        }
        .onDisappear { vm.cancel() }
        .sheet(isPresented: $showTransfer) {
            GiftTransferSheet(owned: owned, me: me) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { close() }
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

    private func close() {
        if let floatingClose { floatingClose() } else { dismiss() }
    }

    // MARK: Card

    private func cardBody(layout: CardLayout, compact: Bool, plain: Bool) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                hero(compact: compact, plain: plain)
                    .frame(height: layout.heroHeight)
                details(compact: compact)
            }
        }
        .scrollDisabled(!layout.scrolls)
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: layout.cardHeight)
        .clipShape(Self.cardShape)
        .background {
            ZStack {
                Self.cardShape
                    .fill(p.bg)
                    .shadow(color: .black.opacity(0.35), radius: 24, y: 10)
                Color.clear
                    .fluxGlass(Self.cardShape, tint: p.bg.opacity(0.8), fallbackTint: p.bg)
            }
        }
        .overlay(Self.cardShape.strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
        .frame(maxWidth: 600)
    }

    // MARK: Hero

    private func hero(compact: Bool, plain: Bool) -> some View {
        GeometryReader { geo in
            let chrome = CardLayout.topBar + CardLayout.title + (compact ? 0 : CardLayout.actions)
            let area = max(geo.size.height - chrome, 40)
            let modelSize = min(area * 0.88, geo.size.width * 0.52)
            ZStack(alignment: .top) {
                HeroArt(vm: vm, modelSize: modelSize, modelCenterY: CardLayout.topBar + area / 2)
                VStack(spacing: 0) {
                    GlassGroup(spacing: 12) {
                        HStack {
                            GlassCircleButton(systemName: "xmark", foreground: plain ? p.text : .white) { close() }
                            Spacer()
                            moreMenu(foreground: plain ? p.text : .white)
                                .opacity(compact ? 0 : 1)
                                .allowsHitTesting(!compact)
                        }
                    }
                    .frame(height: 36)
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 8)
                    Spacer(minLength: 0)
                    HeroTitle(vm: vm, giftName: collection.giftName, fallback: settings.t("nft_collectible"),
                              plainText: p.text, plainMuted: p.muted)
                        .frame(height: 58)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 12)
                    Collapsible(collapsed: compact, height: CardLayout.actions, order: 0) {
                        actionRow(plain: plain)
                            .frame(height: 58)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 14)
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .clipped()
    }

    private func actionRow(plain: Bool) -> some View {
        GlassGroup(spacing: 10) {
            HStack(spacing: 10) {
                GlassActionButton(icon: "arrowshape.turn.up.right.fill", title: settings.t("gift_transfer"),
                                  foreground: plain ? p.text : .white) {
                    showTransfer = true
                }
                GlassActionButton(icon: owned.isWorn ? "crown.fill" : "crown",
                                  title: settings.t(owned.isWorn ? "gift_take_off" : "gift_wear"),
                                  foreground: plain ? p.text : .white) {
                    toggleWear()
                }
                GlassActionButton(icon: "tag.fill", title: settings.t("gift_sell"),
                                  foreground: plain ? p.text : .white) {
                    confirmSell = true
                }
            }
        }
        .disabled(!isMine || preparing)
    }

    private func moreMenu(foreground: Color) -> some View {
        GlassMenuButton(accessibilityLabel: settings.t("more")) {
            var items = [
                GlassMenuItem(title: settings.t(owned.isPinned ? "unpin_from_profile" : "pin_to_profile"),
                              systemImage: owned.isPinned ? "pin.slash" : "pin") {
                    GiftService(context: context).togglePin(owned)
                    Haptics.selection()
                },
                GlassMenuItem(title: settings.t(owned.isHidden ? "gift_show" : "gift_hide"),
                              systemImage: owned.isHidden ? "eye" : "eye.slash") { toggleHidden() },
            ]
            if let n = owned.nftNumber {
                let name = "\(collection.giftName) #\(n)"
                items.append(GlassMenuItem(title: settings.t("gift_copy_name"), systemImage: "doc.on.doc") {
                    UIPasteboard.general.string = name
                    Haptics.success()
                })
            }
            return items
        } label: {
            GlassCircleLabel(systemName: "ellipsis", foreground: foreground)
        }
        .frame(width: 36, height: 36)
        .disabled(!isMine || preparing)
    }

    // MARK: Details

    private func details(compact: Bool) -> some View {
        VStack(spacing: 0) {
            infoTable(compact: compact)
            Collapsible(collapsed: compact || !isMine, height: CardLayout.footer, order: 3) {
                HStack(spacing: 6) {
                    Text(settings.t(owned.isHidden ? "gift_hidden_in_profile" : "gift_visible_in_profile"))
                        .foregroundStyle(p.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Button {
                        toggleHidden()
                    } label: {
                        Text(settings.t(owned.isHidden ? "gift_show" : "gift_hide"))
                            .foregroundStyle(p.accent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3)
                            .fluxGlass(Capsule(), tint: p.accent.opacity(0.18), interactive: true,
                                       fallbackTint: p.accent.opacity(0.12))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(PressableStyle())
                }
                .font(.roboto(13))
                .frame(maxWidth: .infinity)
                .frame(height: 24)
                .padding(.top, 12)
            }
            Collapsible(collapsed: compact, height: CardLayout.button, order: 4) {
                mainButton
                    .frame(height: 50)
                    .padding(.top, 12)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .padding(.bottom, 16)
        .overlay(alignment: .top) {
            if let message = errorText {
                Text(message)
                    .font(.roboto(13, .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(p.danger, in: Capsule())
                    .offset(y: -18)
                    .transition(.opacity)
                    .onTapGesture { errorText = nil }
            }
        }
    }

    private func infoTable(compact: Bool) -> some View {
        let random = settings.t("nft_random")
        return VStack(spacing: 0) {
            Collapsible(collapsed: compact, height: CardLayout.row + 0.5, order: 1) {
                VStack(spacing: 0) {
                    InfoRow(label: settings.t("nft_owner")) { ownerView }
                    divider
                }
            }
            InfoRow(label: settings.t("nft_model")) { ModelValue(vm: vm, random: random) }
            divider
            InfoRow(label: settings.t("nft_symbol")) { PatternValue(vm: vm, random: random) }
            divider
            InfoRow(label: settings.t("nft_backdrop")) { BackdropValue(vm: vm, random: random) }
            divider
            Collapsible(collapsed: compact, height: CardLayout.row + 0.5, order: 2) {
                VStack(spacing: 0) {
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
                }
            }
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
                            .fluxGlass(Capsule(), tint: p.accent.opacity(0.22), interactive: true,
                                       fallbackTint: p.accent.opacity(0.16))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(PressableStyle())
                    Spacer(minLength: 0)
                }
                .frame(height: 26)
            }
        }
        .fluxGlass(RoundedRectangle(cornerRadius: 16, style: .continuous), tint: p.surface.opacity(0.55),
                   fallbackTint: p.surface)
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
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
        } else {
            PrimaryButton(title: settings.t("nft_ok")) { close() }
        }
    }

    // MARK: Actions

    /// Roll + save (quick, before anything animates), then decode everything the roulette needs in
    /// the background, then start the animation. The card shrinks to the compact layout at once.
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
            vm.run(to: look, number: number)
            preparing = false
        }
    }

    private func toggleWear() {
        guard owned.isNFT else {
            Haptics.error()
            withAnimation(.easeOut(duration: 0.2)) { errorText = settings.t("gift_wear_need_upgrade") }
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
        close()
        // Delete after the card is gone so no view reads a deleted model.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            service.sell(target, owner: owner)
            toasts.show(String(format: settings.t("gift_sold"), stars), .success)
        }
    }
}

/// A block that is always in the tree. Collapsing animates its height to 0 (with the card's
/// spring) and fades it quickly; expanding fades it in with a short cascade by `order`.
private struct Collapsible<Content: View>: View {
    let collapsed: Bool
    let height: CGFloat
    let order: Int
    @ViewBuilder var content: Content

    var body: some View {
        content
            .frame(height: height, alignment: .top)
            .opacity(collapsed ? 0 : 1)
            .animation(collapsed ? .easeOut(duration: 0.12)
                       : .easeOut(duration: 0.28).delay(0.12 + 0.05 * Double(order)), value: collapsed)
            .frame(height: collapsed ? 0 : height, alignment: .top)
            .clipped()
            .allowsHitTesting(!collapsed)
            .accessibilityHidden(collapsed)
    }
}

/// Card heights from the safe-area height. Every block has a fixed height, so the details height is
/// exact and the hero gets the rest: no gap under the card, nothing cut off.
private struct CardLayout {
    static let topBar: CGFloat = 60      // 16 + 36 + 8
    static let title: CGFloat = 70       // 58 + 12
    static let actions: CGFloat = 72     // 58 + 14
    static let row: CGFloat = 44         // 26 + 2 * 9
    static let footer: CGFloat = 36      // 12 + 24
    static let button: CGFloat = 62      // 12 + 50
    static let topGap: CGFloat = 24      // keep a strip of the screen visible above the card

    let heroHeight: CGFloat
    let cardHeight: CGFloat
    let scrolls: Bool

    init(available: CGFloat, compact: Bool, mine: Bool) {
        let room = max(available - 8 - Self.topGap, 320)
        let rows: CGFloat = compact ? 4 : 6
        let table = rows * Self.row + (rows - 1) * 0.5
        let extra: CGFloat = compact ? 0 : ((mine ? Self.footer : 0) + Self.button)
        let details = 12 + table + extra + 16
        let chrome = Self.topBar + Self.title + (compact ? 0 : Self.actions)
        let minHero = chrome + (compact ? 150 : 110)
        let maxHero = chrome + (compact ? 230 : 250)
        if minHero + details > room {
            scrolls = true
            heroHeight = minHero
            cardHeight = room
        } else {
            scrolls = false
            heroHeight = min(room - details, maxHero)
            cardHeight = heroHeight + details
        }
    }
}

// MARK: - Isolated roulette views (each observes only what it shows)

private struct HeroArt: View {
    let vm: GiftUpgradeViewModel
    let modelSize: CGFloat
    let modelCenterY: CGFloat

    var body: some View {
        NFTHero(modelFile: vm.modelFile, backdrop: vm.backdrop, pattern: vm.pattern,
                animateModel: vm.animateModel, modelSize: modelSize, modelCenterY: modelCenterY,
                plain: vm.isPlain)
    }
}

/// Name + drum line. The drum shows the value that is currently spinning: model names, then
/// backdrop names, then symbol names; the model name once finished.
private struct HeroTitle: View {
    let vm: GiftUpgradeViewModel
    let giftName: String
    let fallback: String
    let plainText: Color
    let plainMuted: Color

    var body: some View {
        let plain = vm.isPlain
        let suffix = vm.phase == .finished ? (vm.number.map { " #" + NFTStats.grouped($0) } ?? "") : ""
        let line: String = {
            switch vm.phase {
            case .backdrop: return vm.backdrop.name
            case .pattern: return vm.pattern.name
            default: return vm.model?.name ?? fallback
            }
        }()
        VStack(spacing: 4) {
            (Text(giftName) + Text(suffix).foregroundStyle((plain ? plainText : Color.white).opacity(0.55)))
                .font(.roboto(26, .bold))
                .foregroundStyle(plain ? plainText : .white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(height: 32)
            SlotValue(key: line, title: line, color: plain ? plainMuted : vm.backdrop.textColor,
                      font: .roboto(15, .medium), alignment: .center, height: 22)
                .frame(maxWidth: 280)
        }
        .shadow(color: .black.opacity(plain ? 0 : 0.22), radius: 6, y: 1)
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

/// Result banner at the very top of the screen (inside the safe area), above the compact card.
private struct UpgradeBanner: View {
    let vm: GiftUpgradeViewModel
    let giftName: String
    let titleFormat: String

    var body: some View {
        ZStack {
            if vm.showBanner {
                HStack(spacing: 12) {
                    NFTThumbImage(file: vm.modelFile, size: 36)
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
                .padding(10)
                .background(Color(hex: 0x111827, opacity: 0.94),
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(.horizontal, 12)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }
}

/// Invisible view that observes only the confetti trigger and the landed backdrop. It prepares the
/// window-level fireworks when the backdrop lands and fires them when the last symbol has settled.
private struct FireworksTrigger: View {
    let vm: GiftUpgradeViewModel
    let token: String
    let accent: Color

    private func colors(_ backdrop: NFTBackdrop?) -> [UIColor] {
        [
            backdrop.map { NFTAssets.uiColor($0.center) } ?? .white,
            backdrop.map { NFTAssets.uiColor($0.edge) } ?? UIColor(accent),
            UIColor(Tokens.Brand.gold), .white, UIColor(accent), UIColor(Color(hex: 0xF472B6)),
        ]
    }

    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .onChange(of: vm.confettiBackdrop) { _, backdrop in
                FireworksOverlay.shared.prepare(colors: colors(backdrop))
            }
            .onChange(of: vm.confetti) { _, value in
                guard value > 0 else { return }
                FireworksOverlay.shared.fire(token: "\(token)-\(value)", colors: colors(vm.confettiBackdrop))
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
                .frame(width: 100, alignment: .leading)
            value
        }
        .padding(.horizontal, 14)
        .frame(height: CardLayout.row)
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
