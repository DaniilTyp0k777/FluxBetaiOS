import SwiftUI
import SwiftData

/// Drives the three-stage roulette: model, then backdrop, then pattern, then the reveal.
@MainActor
final class GiftUpgradeViewModel: ObservableObject {
    enum Phase: Equatable { case idle, model, backdrop, pattern, finished }

    @Published private(set) var phase: Phase
    @Published private(set) var model: PPModel?
    @Published private(set) var backdrop: PPBackdrop
    @Published private(set) var pattern: PPPattern
    @Published private(set) var number: Int?
    @Published private(set) var confetti = 0
    @Published var showBanner = false

    private let catalog = PlushPepe.shared
    private let feedback = RouletteFeedback()
    private var runner: Task<Void, Never>?

    init(owned: OwnedGift) {
        if let look = owned.nftLook {
            phase = .finished
            model = look.model
            backdrop = look.backdrop
            pattern = look.pattern
            number = owned.nftNumber
        } else {
            phase = .idle
            model = nil
            backdrop = PlushPepe.shared.defaultBackdrop
            pattern = PlushPepe.shared.defaultPattern
            number = nil
        }
    }

    func cancel() {
        runner?.cancel()
        runner = nil
    }

    var isSpinning: Bool { phase == .model || phase == .backdrop || phase == .pattern }
    var modelFile: String { model?.file ?? catalog.originalFile }
    /// The Lottie plays whenever the model is not cycling.
    var animateModel: Bool { phase != .model }
    var backdropRevealed: Bool { phase == .backdrop || phase == .pattern || phase == .finished }
    var patternRevealed: Bool { phase == .pattern || phase == .finished }

    /// Ease-in curve: fast at first, slowing toward the stop.
    static func intervals(count: Int, from: Double, to: Double) -> [Double] {
        (0..<count).map { i in
            let t = Double(i) / Double(max(count - 1, 1))
            return from + (to - from) * pow(t, 2.2)
        }
    }

    func run(to result: NFTLook, number: Int) {
        runner?.cancel()
        runner = Task { [weak self] in
            await self?.animate(to: result, number: number)
        }
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    private func animate(to result: NFTLook, number: Int) async {
        feedback.prepare()

        // 1. Model: a new random model about every 0.5 s, slowing down, then the result.
        withAnimation(.easeInOut(duration: 0.2)) { phase = .model }
        let modelSteps = Self.intervals(count: 10, from: 0.3, to: 0.95)
        for (i, dt) in modelSteps.enumerated() {
            if Task.isCancelled { return }
            let last = i == modelSteps.count - 1
            let next = last ? result.model : catalog.randomModel(excluding: model?.name)
            withAnimation(.spring(response: min(0.42, dt * 0.9), dampingFraction: 0.78)) { model = next }
            if last { feedback.stop() } else { feedback.tick(Double(i) / Double(modelSteps.count)) }
            await pause(dt)
        }
        await pause(0.35)

        // 2. Backdrop roulette.
        withAnimation(.easeInOut(duration: 0.2)) { phase = .backdrop }
        let backdropSteps = Self.intervals(count: 20, from: 0.07, to: 0.6)
        for (i, dt) in backdropSteps.enumerated() {
            if Task.isCancelled { return }
            let last = i == backdropSteps.count - 1
            let next = last ? result.backdrop : catalog.randomBackdrop(excluding: backdrop.name)
            withAnimation(.easeInOut(duration: min(0.34, dt * 0.9))) { backdrop = next }
            if last { feedback.stop() } else { feedback.tick(Double(i) / Double(backdropSteps.count)) }
            await pause(dt)
        }
        await pause(0.35)

        // 3. Pattern roulette.
        withAnimation(.easeInOut(duration: 0.2)) { phase = .pattern }
        let patternSteps = Self.intervals(count: 20, from: 0.07, to: 0.6)
        for (i, dt) in patternSteps.enumerated() {
            if Task.isCancelled { return }
            let last = i == patternSteps.count - 1
            let next = last ? result.pattern : catalog.randomPattern(excluding: pattern.name)
            withAnimation(.easeInOut(duration: min(0.34, dt * 0.9))) { pattern = next }
            if last { feedback.stop() } else { feedback.tick(Double(i) / Double(patternSteps.count)) }
            await pause(dt)
        }
        await pause(0.25)

        // 4. Reveal: number, banner, confetti.
        withAnimation(.spring(response: 0.5, dampingFraction: 0.72)) {
            self.number = number
            phase = .finished
            showBanner = true
        }
        confetti += 1
        Haptics.success()
        await pause(3.6)
        if Task.isCancelled { return }
        withAnimation(.easeInOut(duration: 0.35)) { showBanner = false }
    }
}

/// Full-screen Telegram-style upgrade: hero card, slot-machine info table, upgrade button, confetti.
struct GiftUpgradeView: View {
    let owned: OwnedGift
    let me: Account
    @StateObject private var vm: GiftUpgradeViewModel
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var p
    @State private var errorText: String?

    init(owned: OwnedGift, me: Account) {
        self.owned = owned
        self.me = me
        _vm = StateObject(wrappedValue: GiftUpgradeViewModel(owned: owned))
    }

    private var catalog: PlushPepe { PlushPepe.shared }
    private var def: GiftDefinition? { GiftCatalog.find(owned.catalogID) }

    var body: some View {
        ZStack {
            p.bg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    topBar
                    hero
                    if vm.phase == .idle {
                        Text(settings.t("nft_upgrade_hint"))
                            .font(.roboto(14))
                            .foregroundStyle(p.muted)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 12)
                    }
                    NFTInfoTable(items: infoItems)
                    actionButton
                    if let errorText {
                        Text(errorText).font(.roboto(13)).foregroundStyle(p.danger)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .scrollDisabled(vm.isSpinning)

            ConfettiView(trigger: vm.confetti,
                         colors: [vm.backdrop.centerColor, vm.backdrop.edgeColor, Tokens.Brand.gold,
                                  .white, p.accent, Color(hex: 0xF472B6)])
                .ignoresSafeArea()

            if vm.showBanner {
                VStack {
                    banner
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .interactiveDismissDisabled(vm.isSpinning)
        .onDisappear { vm.cancel() }
    }

    private var topBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(p.text)
                    .frame(width: 36, height: 36)
                    .background(p.surface, in: Circle())
            }
            .buttonStyle(PressableStyle())
            .disabled(vm.isSpinning)
            .opacity(vm.isSpinning ? 0.4 : 1)
            Spacer()
            HStack(spacing: 4) {
                Image(systemName: "star.fill").foregroundStyle(Tokens.Brand.gold)
                Text("\(me.stars)").font(.roboto(14, .medium)).foregroundStyle(p.text)
                    .contentTransition(.numericText())
            }
        }
        .padding(.top, 12)
    }

    private var hero: some View {
        NFTHero(modelFile: vm.modelFile, backdrop: vm.backdrop, pattern: vm.pattern,
                animateModel: vm.animateModel, modelScale: 0.55, modelOffset: -18)
            .frame(height: 320)
            .overlay(alignment: .bottom) {
                VStack(spacing: 2) {
                    Text(catalog.giftName)
                        .font(.roboto(22, .bold))
                        .foregroundStyle(.white)
                    ZStack {
                        Text(subtitle)
                            .font(.roboto(14, .medium))
                            .foregroundStyle(vm.backdrop.textColor)
                            .id(subtitle)
                            .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity),
                                                    removal: .move(edge: .top).combined(with: .opacity)))
                    }
                    .frame(height: 20)
                    .clipped()
                }
                .shadow(color: .black.opacity(0.25), radius: 6, y: 1)
                .padding(.bottom, 18)
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .shadow(color: vm.backdrop.edgeColor.opacity(0.35), radius: 18, y: 8)
    }

    private var subtitle: String {
        switch vm.phase {
        case .idle: return settings.t("nft_collectible")
        case .model, .backdrop, .pattern: return settings.t("nft_upgrading")
        case .finished: return vm.number.map { "#\($0)" } ?? ""
        }
    }

    private var infoItems: [NFTInfoItem] {
        let random = settings.t("nft_random")
        let owner = owned.nftOwnerName ?? me.name
        var items = [NFTInfoItem(id: "owner", label: settings.t("nft_owner"), key: "owner", value: owner)]
        if let model = vm.model {
            items.append(NFTInfoItem(id: "model", label: settings.t("nft_model"), key: model.name, value: model.name,
                                     rarity: vm.phase == .model ? nil : PlushPepe.rarity(model.rarityPermille)))
        } else {
            items.append(NFTInfoItem(id: "model", label: settings.t("nft_model"), key: "random", value: random, muted: true))
        }
        if vm.backdropRevealed {
            items.append(NFTInfoItem(id: "backdrop", label: settings.t("nft_backdrop"), key: vm.backdrop.name,
                                     value: vm.backdrop.name,
                                     rarity: vm.phase == .backdrop ? nil : PlushPepe.rarity(vm.backdrop.rarityPermille)))
        } else {
            items.append(NFTInfoItem(id: "backdrop", label: settings.t("nft_backdrop"), key: "random", value: random, muted: true))
        }
        if vm.patternRevealed {
            items.append(NFTInfoItem(id: "pattern", label: settings.t("nft_symbol"), key: vm.pattern.name,
                                     value: vm.pattern.name,
                                     rarity: vm.phase == .pattern ? nil : PlushPepe.rarity(vm.pattern.rarityPermille)))
        } else {
            items.append(NFTInfoItem(id: "pattern", label: settings.t("nft_symbol"), key: "random", value: random, muted: true))
        }
        let value = (def?.price ?? 0) + GiftCatalog.upgradePrice
        items.append(NFTInfoItem(id: "value", label: settings.t("nft_value"), key: "value", value: "\(value) ★"))
        return items
    }

    @ViewBuilder
    private var actionButton: some View {
        switch vm.phase {
        case .idle:
            PrimaryButton(title: String(format: settings.t("nft_upgrade_for"), GiftCatalog.upgradePrice)) {
                startUpgrade()
            }
        case .model, .backdrop, .pattern:
            PrimaryButton(title: settings.t("nft_upgrading"), busy: true) {}
        case .finished:
            PrimaryButton(title: settings.t("nft_done")) { dismiss() }
        }
    }

    private var banner: some View {
        HStack(spacing: 12) {
            NFTGiftArtwork(modelFile: vm.modelFile, backdrop: vm.backdrop, pattern: vm.pattern, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(String(format: settings.t("nft_upgraded_title"), catalog.giftName))
                    .font(.roboto(15, .bold))
                    .foregroundStyle(p.text)
                Text(vm.number.map { "\(catalog.giftName) #\($0)" } ?? "")
                    .font(.roboto(13))
                    .foregroundStyle(p.muted)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(p.border.opacity(0.6), lineWidth: 1))
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private func startUpgrade() {
        errorText = nil
        do {
            let service = GiftService(context: context)
            guard let look = try service.upgrade(owned, payer: me), let number = owned.nftNumber else { return }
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
}
