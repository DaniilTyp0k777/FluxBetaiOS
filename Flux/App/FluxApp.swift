import SwiftUI
import SwiftData

@main
@MainActor
struct FluxApp: App {
    private let container: ModelContainer
    @StateObject private var session: SessionStore
    @StateObject private var settings = AppSettings()
    @StateObject private var toasts = ToastCenter()
    @StateObject private var audio = AudioPlayerCenter()

    init() {
        FluxFont.registerAll()
        let container: ModelContainer
        do {
            container = try ModelContainer(for: Account.self, Chat.self, Message.self, OwnedGift.self)
        } catch {
            fatalError("Could not open the local store: \(error)")
        }
        self.container = container
        _session = StateObject(wrappedValue: SessionStore(context: container.mainContext))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
                .environmentObject(settings)
                .environmentObject(toasts)
                .environmentObject(audio)
                .modelContainer(container)
        }
    }
}
