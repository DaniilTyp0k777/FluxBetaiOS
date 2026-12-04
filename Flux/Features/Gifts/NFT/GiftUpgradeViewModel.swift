import SwiftUI

/// Drives the three-stage roulette (model, backdrop, pattern) and the reveal.
@MainActor
final class GiftUpgradeViewModel: ObservableObject {
    enum Phase: Equatable { case idle, model, backdrop, pattern, finished }

    @Published private(set) var phase: Phase
    @Published private(set) var model: NFTModel?
    @Published private(set) var backdrop: NFTBackdrop
    @Published private(set) var pattern: NFTPattern
    @Published private(set) var number: Int?
    @Published private(set) var confetti = 0
    @Published var showBanner = false

    private let catalog: NFTCollection
    private let feedback = RouletteFeedback()
    private var runner: Task<Void, Never>?

    init(owned: OwnedGift) {
        catalog = owned.collection
        if let look = owned.nftLook {
            phase = .finished
            model = look.model
            backdrop = look.backdrop
            pattern = look.pattern
            number = owned.nftNumber
        } else {
            phase = .idle
            model = nil
            backdrop = owned.collection.defaultBackdrop
            pattern = owned.collection.defaultPattern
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

    /// Step delays: quick at first, growing toward the stop (ease-out in time).
    static func intervals(count: Int, from: Double, to: Double) -> [Double] {
        (0..<count).map { i in
            let t = Double(i) / Double(max(count - 1, 1))
            return from + (to - from) * pow(t, 2.2)
        }
    }

    /// easeOutCubic for regular steps, a long easeOutExpo for the landing step.
    private static func step(_ duration: Double) -> Animation {
        .timingCurve(0.33, 1, 0.68, 1, duration: duration)
    }

    private static let landing = Animation.timingCurve(0.16, 1, 0.3, 1, duration: 0.95)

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

        // 1. Model: a new random model about every 0.3-0.9 s, then the result lands.
        withAnimation(.easeOut(duration: 0.2)) { phase = .model }
        let modelSteps = Self.intervals(count: 10, from: 0.32, to: 0.9)
        for (i, dt) in modelSteps.enumerated() {
            if Task.isCancelled { return }
            let last = i == modelSteps.count - 1
            let next: NFTModel? = last ? result.model
                : catalog.randomModel(excluding: [model?.name ?? "", result.model.name])
            withAnimation(last ? Self.landing : Self.step(min(dt * 0.95, 0.6))) { model = next }
            if last { feedback.stop() } else { feedback.tick(Double(i) / Double(modelSteps.count)) }
            await pause(last ? 0.95 : dt)
        }

        // 2. Backdrop roulette.
        withAnimation(.easeOut(duration: 0.25)) { phase = .backdrop }
        let backdropSteps = Self.intervals(count: 18, from: 0.08, to: 0.6)
        for (i, dt) in backdropSteps.enumerated() {
            if Task.isCancelled { return }
            let last = i == backdropSteps.count - 1
            let next = last ? result.backdrop
                : catalog.randomBackdrop(excluding: [backdrop.name, result.backdrop.name])
            withAnimation(last ? Self.landing : Self.step(min(dt * 0.95, 0.5))) { backdrop = next }
            if last { feedback.stop() } else { feedback.tick(Double(i) / Double(backdropSteps.count)) }
            await pause(last ? 0.95 : dt)
        }

        // 3. Pattern roulette.
        withAnimation(.easeOut(duration: 0.25)) { phase = .pattern }
        let patternSteps = Self.intervals(count: 18, from: 0.08, to: 0.6)
        for (i, dt) in patternSteps.enumerated() {
            if Task.isCancelled { return }
            let last = i == patternSteps.count - 1
            let next = last ? result.pattern
                : catalog.randomPattern(excluding: [pattern.name, result.pattern.name])
            withAnimation(last ? Self.landing : Self.step(min(dt * 0.95, 0.5))) { pattern = next }
            if last { feedback.stop() } else { feedback.tick(Double(i) / Double(patternSteps.count)) }
            await pause(last ? 0.95 : dt)
        }

        // 4. Reveal. Everything was saved and decoded before the roulette started; here only the
        // GPU confetti fires and a few labels change. The banner comes in a beat later.
        if Task.isCancelled { return }
        confetti += 1
        feedback.success()
        withAnimation(.easeOut(duration: 0.3)) {
            self.number = number
            phase = .finished
        }
        await pause(0.4)
        if Task.isCancelled { return }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { showBanner = true }
        await pause(3.2)
        if Task.isCancelled { return }
        withAnimation(.easeInOut(duration: 0.3)) { showBanner = false }
    }
}
