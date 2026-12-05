import SwiftUI
import SwiftData

struct RootView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var toasts: ToastCenter
    @Environment(\.modelContext) private var context
    @Environment(\.colorScheme) private var systemScheme

    private var interfaceStyle: UIUserInterfaceStyle {
        guard session.current != nil else { return .light }
        switch settings.appearance {
        case .system: return .unspecified
        case .light: return .light
        case .dark: return .dark
        }
    }

    var body: some View {
        let palette = session.current == nil
            ? Palette(dark: false, accent: settings.accent, wallpaper: settings.wallpaper)
            : settings.palette(system: systemScheme)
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
        .tint(palette.accent)
        .animation(.easeInOut(duration: 0.35), value: settings.accent)
        .animation(.easeInOut(duration: 0.35), value: settings.wallpaper)
        .animation(.easeInOut(duration: 0.35), value: settings.appearance)
        // The window's own style (not preferredColorScheme): switching back to "Auto" works
        // immediately and sheets / covers / the glass menu window follow it too.
        .onAppear { WindowStyle.apply(interfaceStyle) }
        .onChange(of: interfaceStyle) { _, style in WindowStyle.apply(style) }
        .modifier(ToastHost(center: toasts))
        .task { GiftMigration.run(context: context) }
    }
}

enum AppTab: String, CaseIterable, Identifiable {
    case chats, settings
    var id: String { rawValue }
    var titleKey: String { "tab_\(rawValue)" }
    var icon: String {
        switch self {
        case .chats: return "bubble.left.and.bubble.right.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

/// Floating glass tab bar over two navigation stacks (Chats, Settings). Each tab keeps its own
/// stack and state; the bar hides while a screen is pushed.
struct MainView: View {
    let me: Account
    @StateObject private var router = Router()
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.palette) private var p
    @Query private var chats: [Chat]
    @State private var newSheet: ChatListViewModel.Sheet?

    init(me: Account) {
        self.me = me
        let owner = me.id
        _chats = Query(filter: #Predicate<Chat> { $0.ownerID == owner })
    }

    var body: some View {
        let unread = chats.filter { $0.unread > 0 && !$0.isMuted && !settings.isArchived($0.id) }.count
        let atRoot = router.isAtRoot
        ZStack(alignment: .bottom) {
            stack(.chats, path: $router.chatsPath) { ChatListView(me: me) }
            stack(.settings, path: $router.settingsPath) { SettingsView(me: me, active: router.tab == .settings) }

            TabBarRow(tab: router.tab, unread: unread, showCompose: router.tab == .chats,
                      onSelect: { router.select($0) }, composeItems: composeItems)
                .padding(.horizontal, 16)
                .padding(.bottom, 4)
                .offset(y: atRoot ? 0 : 140)
                .opacity(atRoot ? 1 : 0)
                .allowsHitTesting(atRoot)
                .animation(.spring(response: 0.4, dampingFraction: 0.86), value: atRoot)
                .ignoresSafeArea(.keyboard)
        }
        .environmentObject(router)
        .sheet(item: $newSheet) { sheet in
            Group {
                switch sheet {
                case .contact: NewContactSheet(me: me)
                case .group: CreateGroupSheet(me: me, kind: .group)
                case .channel: CreateGroupSheet(me: me, kind: .channel)
                }
            }
            .environmentObject(router)
        }
    }

    private func composeItems() -> [GlassMenuItem] {
        [
            GlassMenuItem(title: settings.t("new_contact"), systemImage: "person.badge.plus") { newSheet = .contact },
            GlassMenuItem(title: settings.t("new_group"), systemImage: "person.2") { newSheet = .group },
            GlassMenuItem(title: settings.t("new_channel"), systemImage: "megaphone") { newSheet = .channel },
        ]
    }

    private func stack<Root: View>(_ tab: AppTab, path: Binding<[Route]>, @ViewBuilder root: () -> Root) -> some View {
        let active = router.tab == tab
        return NavigationStack(path: path) {
            root()
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Route.self) { route in
                    destination(route)
                        .toolbar(.hidden, for: .navigationBar)
                }
        }
        .opacity(active ? 1 : 0)
        .scaleEffect(active ? 1 : 0.985)
        .allowsHitTesting(active)
        .accessibilityHidden(!active)
        .animation(.easeOut(duration: 0.2), value: active)
    }

    @ViewBuilder
    private func destination(_ route: Route) -> some View {
        switch route {
        case .chat(let id):
            ChatView(chatID: id, me: me)
        case .settings:
            SettingsView(me: me, active: true)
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
    @Published var tab: AppTab = .chats
    @Published var chatsPath: [Route] = []
    @Published var settingsPath: [Route] = []

    var isAtRoot: Bool { tab == .chats ? chatsPath.isEmpty : settingsPath.isEmpty }

    func select(_ newTab: AppTab) {
        guard newTab != tab else {
            // Second tap on the current tab pops to its root.
            if tab == .chats { chatsPath = [] } else { settingsPath = [] }
            return
        }
        Haptics.selection()
        tab = newTab
    }

    func open(_ route: Route) {
        if case .settings = route {
            select(.settings)
            return
        }
        if case .chat = route { tab = .chats }
        switch tab {
        case .chats: chatsPath.append(route)
        case .settings: settingsPath.append(route)
        }
    }

    func back() {
        switch tab {
        case .chats: if !chatsPath.isEmpty { chatsPath.removeLast() }
        case .settings: if !settingsPath.isEmpty { settingsPath.removeLast() }
        }
    }

    func openChat(_ id: UUID) {
        tab = .chats
        chatsPath = [.chat(id)]
    }
}

enum WindowStyle {
    @MainActor
    static func apply(_ style: UIUserInterfaceStyle) {
        for scene in UIApplication.shared.connectedScenes {
            guard let scene = scene as? UIWindowScene else { continue }
            for window in scene.windows where !(window is GlassMenuWindow) {
                UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve) {
                    window.overrideUserInterfaceStyle = style
                }
            }
        }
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
