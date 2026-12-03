import SwiftUI

/// Stars balance (tg_stars). There is no payment backend, so packs are credited locally.
struct StarsView: View {
    let me: Account
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var toasts: ToastCenter
    @EnvironmentObject private var router: Router
    @Environment(\.modelContext) private var context
    @Environment(\.palette) private var p

    private let packs = [50, 100, 250, 500, 1000, 2500, 10000, 50000]

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "star.fill")
                .font(.system(size: 48))
                .foregroundStyle(Tokens.Brand.gold)
                .symbolEffect(.bounce, value: me.stars)
            Text("\(me.stars)")
                .font(.roboto(34, .bold, relativeTo: .largeTitle))
                .foregroundStyle(p.text)
                .contentTransition(.numericText())
            Text(settings.t("stars_balance"))
                .font(.roboto(13))
                .foregroundStyle(p.muted)
        }
        .padding(.vertical, 16)

        SectionLabel(text: settings.t("stars_top_up"))
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(packs, id: \.self) { amount in
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { me.stars += amount }
                    try? context.save()
                    toasts.show(String(format: settings.t("stars_added"), amount), .success)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "star.fill").foregroundStyle(Tokens.Brand.gold)
                        Text("+\(amount)").font(.roboto(15, .medium)).foregroundStyle(p.text)
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(p.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous).stroke(p.border, lineWidth: 1))
                }
                .buttonStyle(PressableStyle())
            }
        }
        Text(settings.t("stars_local_note"))
            .font(.roboto(12))
            .foregroundStyle(p.muted)
            .multilineTextAlignment(.center)
            .padding(.top, 4)
        Button { router.open(.giftShop(nil)) } label: {
            SettingsRow(icon: "gift", title: settings.t("send_gift")) { Chevron() }
        }
        .buttonStyle(.plain)
        .padding(.top, 8)
    }
}

/// Flux Go / Plus / Premium (settings.js getFluxPlanLabel, renderFluxPlusModal).
struct FluxPlusView: View {
    let me: Account
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var toasts: ToastCenter
    @Environment(\.modelContext) private var context
    @Environment(\.palette) private var p

    private struct Tier: Identifiable {
        let id: String
        let title: String
        let stars: Int
        let perks: [String]
    }

    private var tiers: [Tier] {
        [
            Tier(id: "go", title: "Flux Go", stars: 250, perks: ["plus_perk_badge", "plus_perk_themes"]),
            Tier(id: "plus", title: "Flux Plus", stars: 500, perks: ["plus_perk_badge", "plus_perk_themes", "plus_perk_gifts"]),
            Tier(id: "premium", title: "Flux Premium", stars: 1000, perks: ["plus_perk_badge", "plus_perk_themes", "plus_perk_gifts", "plus_perk_upgrades"]),
        ]
    }

    var body: some View {
        VStack(spacing: 8) {
            if let img = UIImage(named: "fluxplus") {
                Image(uiImage: img).resizable().scaledToFit().frame(height: 120)
            } else {
                Image(systemName: "sparkles").font(.system(size: 56)).foregroundStyle(Tokens.Gradient.logo)
            }
            if me.fluxPlusActive, let until = me.fluxPlusUntil {
                Text(String(format: settings.t("plus_active_until"), until.formatted(date: .abbreviated, time: .omitted)))
                    .font(.roboto(14, .medium))
                    .foregroundStyle(p.success)
            } else {
                Text(settings.t("plus_pitch"))
                    .font(.roboto(14))
                    .foregroundStyle(p.muted)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.vertical, 10)

        ForEach(tiers) { tier in
            let current = me.fluxPlusActive && me.fluxPlusTier == tier.id
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(tier.title).font(.roboto(17, .bold)).foregroundStyle(p.text)
                    Spacer()
                    HStack(spacing: 4) {
                        Image(systemName: "star.fill").foregroundStyle(Tokens.Brand.gold)
                        Text("\(tier.stars) / 30 \(settings.t("days"))").font(.roboto(13)).foregroundStyle(p.muted)
                    }
                }
                ForEach(tier.perks, id: \.self) { perk in
                    Label(settings.t(perk), systemImage: "checkmark")
                        .font(.roboto(13))
                        .foregroundStyle(p.text)
                }
                PrimaryButton(title: current ? settings.t("active") : settings.t("activate"),
                              color: current ? p.success : nil) { activate(tier) }
                    .disabled(current)
            }
            .padding(14)
            .background(p.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous)
                .stroke(current ? p.success : p.border, lineWidth: current ? 2 : 1))
        }
    }

    private func activate(_ tier: Tier) {
        guard me.stars >= tier.stars else {
            toasts.show(settings.t("not_enough_stars"), .error)
            return
        }
        me.stars -= tier.stars
        me.fluxPlusTier = tier.id
        let base = me.fluxPlusActive ? (me.fluxPlusUntil ?? Date()) : Date()
        me.fluxPlusUntil = Calendar.current.date(byAdding: .day, value: 30, to: base)
        try? context.save()
        toasts.show(String(format: settings.t("plus_activated"), tier.title), .success)
    }
}
