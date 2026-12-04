import SwiftUI
import Observation

/// Drives the three-stage roulette (model, backdrop, pattern) and the reveal.
/// @Observable: each view re-renders only for the properties it reads, so a model tick touches the
/// hero art, the title line and the Model row, not the whole sheet.
@MainActor
@Observable
final class GiftUpgradeViewModel {
    enum Phase: Equatable { case idle, model, backdrop, pattern, finished }

    private(set) var phase: Phase
    private(set) var model: NFTModel?
    private(set) var backdrop: NFTBackdrop
    private(set) var pattern: NFTPattern
    private(set) var number: Int?
    private(set) var confetti = 0
    /// Backdrop the confetti is coloured from; set when the backdrop lands, seconds before the burst.
    private(set) var confettiBackdrop: NFTBackdrop?
    var showBanner = false
    /// Compact upgrade window: from the start of the roulette until the result banner has gone.
    private(set) var compact = false

    private let catalog: NFTCollection
    private let feedback = RouletteFeedback()
    @ObservationIgnored private var runner: Task<Void, Never>?

    init(owned: OwnedGift) {
        catalog = owned.collection
        if let look = owned.nftLook {
            phase = .finished
            model = look.model
            backdrop = look.backdrop
            pattern = look.pattern
            number = owned.nftNumber
            confettiBackdrop = look.backdrop
        } else {
            phase = .idle
            model = nil
            backdrop = owned.collection.defaultBackdrop
            pattern = owned.collection.defaultPattern
            number = nil
            confettiBackdrop = nil
        }
    }

    func cancel() {
        runner?.cancel()
        runner = nil
        compact = false
    }

    var isSpinning: Bool { phase == .model || phase == .backdrop || phase == .pattern }
    var modelFile: String { model?.file ?? catalog.originalFile }
    /// The Lottie plays whenever the model is not cycling.
    var animateModel: Bool { phase != .model }
    var backdropRevealed: Bool { phase == .backdrop || phase == .pattern || phase == .finished }
    var patternRevealed: Bool { phase == .pattern || phase == .finished }
    /// Not upgraded and not spinning: plain model, no backdrop or pattern (as in Telegram).
    var isPlain: Bool { phase == .idle }

    /// Step delays: quick at first, growing toward the stop.
    static func intervals(count: Int, from: Double, to: Double) -> [Double] {
        (0..<count).map { i in
            let t = Double(i) / Double(max(count - 1, 1))
            return from + (to - from) * pow(t, 2.2)
        }
    }

    /// In-place cross-fade: ~120 ms on early ticks, slower toward the end.
    private static func fade(_ interval: Double) -> Animation {
        .easeInOut(duration: min(max(interval * 0.55, 0.12), 0.42))
    }

    private static let landing = Animation.easeOut(duration: 0.6)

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

        // 1. Model. The window shrinks to the compact upgrade layout first.
        withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) {
            compact = true
            phase = .model
        }
        let modelSteps = Self.intervals(count: 12, from: 0.22, to: 0.85)
        for (i, dt) in modelSteps.enumerated() {
            if Task.isCancelled { return }
            let last = i == modelSteps.count - 1
            let next: NFTModel? = last ? result.model
                : catalog.randomModel(excluding: [model?.name ?? "", result.model.name])
            withAnimation(last ? Self.landing : Self.fade(dt)) { model = next }
            if last { feedback.stop() } else { feedback.tick(Double(i) / Double(modelSteps.count)) }
            await pause(last ? 0.7 : dt)
        }

        // 2. Backdrop.
        withAnimation(.easeInOut(duration: 0.25)) { phase = .backdrop }
        let backdropSteps = Self.intervals(count: 16, from: 0.12, to: 0.6)
        for (i, dt) in backdropSteps.enumerated() {
            if Task.isCancelled { return }
            let last = i == backdropSteps.count - 1
            let next = last ? result.backdrop
                : catalog.randomBackdrop(excluding: [backdrop.name, result.backdrop.name])
            withAnimation(last ? Self.landing : Self.fade(dt)) { backdrop = next }
            if last { feedback.stop() } else { feedback.tick(Double(i) / Double(backdropSteps.count)) }
            await pause(last ? 0.7 : dt)
        }
        confettiBackdrop = result.backdrop

        // 3. Pattern.
        withAnimation(.easeInOut(duration: 0.25)) { phase = .pattern }
        let patternSteps = Self.intervals(count: 16, from: 0.12, to: 0.6)
        for (i, dt) in patternSteps.enumerated() {
            if Task.isCancelled { return }
            let last = i == patternSteps.count - 1
            let next = last ? result.pattern
                : catalog.randomPattern(excluding: [pattern.name, result.pattern.name])
            withAnimation(last ? Self.landing : Self.fade(dt)) { pattern = next }
            if last {
                // Fireworks start the moment the last symbol stops, before the result card shows.
                feedback.stop()
                confetti += 1
                feedback.success()
            } else {
                feedback.tick(Double(i) / Double(patternSteps.count))
            }
            await pause(last ? 0.7 : dt)
        }

        // 4. Reveal: number, card expands back, banner.
        if Task.isCancelled { return }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) {
            self.number = number
            phase = .finished
        }
        await pause(0.4)
        if Task.isCancelled { return }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { showBanner = true }
        await pause(2.6)
        if Task.isCancelled { return }
        withAnimation(.easeInOut(duration: 0.3)) { showBanner = false }
        await pause(0.2)
        if Task.isCancelled { return }
        // Expand back to the full card; Transfer / Wear / Sell return.
        withAnimation(.spring(response: 0.55, dampingFraction: 0.86)) { compact = false }
    }
}
