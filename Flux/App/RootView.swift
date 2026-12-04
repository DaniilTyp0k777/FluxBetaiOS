import SwiftUI

struct RootView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var toasts: ToastCenter
    @Environment(\.modelContext) private var context

    var body: some View {
        let palette = settings.theme.palette
        Group {
            if let me = session.current {
                MainView(me: me)
                    .id(me.id)
                    .transition(.opacity)
            } else {
                AuthView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.12), value: session.current?.id)
        .environment(\.palette, palette)
        .preferredColorScheme(session.current == nil ? .light : palette.colorScheme)
        .tint(palette.accent)
        .modifier(ToastHost(center: toasts))
        .task { GiftMigration.run(context: context) }
    }
}

struct MainView: View {
    let me: Account
    @StateObject private var router = Router()

    var body: some View {
        NavigationStack(path: $router.path) {
            ChatListView(me: me)
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Route.self) { route in
                    destination(route)
                        .toolbar(.hidden, for: .navigationBar)
                }
        }
        .environmentObject(router)
    }

    @ViewBuilder
    private func destination(_ route: Route) -> some View {
        switch route {
        case .chat(let id):
            ChatView(chatID: id, me: me)
        case .settings:
            SettingsView(me: me)
        case .section(let section):
            SettingsSectionView(section: section, me: me)
        case .giftShop(let recipient):
            GiftShopView(me: me, presetRecipientID: recipient)
        }
    }
}

enum Route: Hashable {
    case chat(UUID)
    case settings
    case section(SettingsSection)
    case giftShop(UUID?)
}

@MainActor
final class Router: ObservableObject {
    @Published var path: [Route] = []

    func open(_ route: Route) { path.append(route) }
    func back() { if !path.isEmpty { path.removeLast() } }
    func openChat(_ id: UUID) {
        path = [.chat(id)]
    }
}

// Keeps the system swipe-back gesture working while custom headers hide the navigation bar.
extension UINavigationController: UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}
