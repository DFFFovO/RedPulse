import SwiftUI

struct MainTabView: View {
    @State private var selectedTab: Int = 0
    @StateObject private var deepLinkHandler = DeepLinkHandler()

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                ProductLibraryView()
            }
            .tabItem {
                Label("产品库", systemImage: "shippingbox.fill")
            }
            .tag(0)

            NavigationStack {
                ContentGeneratorView()
            }
            .tabItem {
                Label("创作", systemImage: "square.and.pencil")
            }
            .tag(1)

            NavigationStack {
                RiskDashboardView()
            }
            .tabItem {
                Label("监控", systemImage: "bell.badge.fill")
            }
            .tag(2)

            NavigationStack {
                DataDashboardView()
            }
            .tabItem {
                Label("数据", systemImage: "chart.bar.fill")
            }
            .tag(3)
        }
        .onAppear {
            setupAppearance()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("DeepLinkNotification"))) { notification in
            if let url = notification.object as? URL {
                _ = deepLinkHandler.handleDeepLink(url)
            }
        }
        .onChange(of: deepLinkHandler.pendingAction) { _, action in
            guard let action = action else { return }
            switch action {
            case .product:   selectedTab = 0
            case .creation:  selectedTab = 1
            case .alert:     selectedTab = 2
            case .dashboard: selectedTab = 3
            }
            deepLinkHandler.consumePendingAction()
        }
        .tint(RPColor.brand)
    }

    private func setupAppearance() {
        let brand = UIColor(RPColor.brand)
        let textSecondary = UIColor(RPColor.textSecondary)

        // Tab bar
        let tabAppearance = UITabBarAppearance()
        tabAppearance.configureWithDefaultBackground()
        tabAppearance.backgroundColor = UIColor.white
        tabAppearance.shadowColor = UIColor(RPColor.border)

        let selected = UITabBarItemAppearance()
        selected.selected.iconColor = brand
        selected.selected.titleTextAttributes = [
            .foregroundColor: brand,
            .font: UIFont.systemFont(ofSize: 10, weight: .semibold)
        ]
        selected.normal.iconColor = textSecondary
        selected.normal.titleTextAttributes = [
            .foregroundColor: textSecondary,
            .font: UIFont.systemFont(ofSize: 10, weight: .regular)
        ]
        tabAppearance.stackedLayoutAppearance = selected
        tabAppearance.inlineLayoutAppearance = selected
        tabAppearance.compactInlineLayoutAppearance = selected

        UITabBar.appearance().standardAppearance = tabAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabAppearance

        // Nav bar
        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithDefaultBackground()
        navAppearance.backgroundColor = UIColor.white
        navAppearance.shadowColor = .clear
        navAppearance.titleTextAttributes = [
            .foregroundColor: UIColor(RPColor.textPrimary),
            .font: UIFont.systemFont(ofSize: 17, weight: .semibold)
        ]
        navAppearance.largeTitleTextAttributes = [
            .foregroundColor: UIColor(RPColor.textPrimary),
            .font: UIFont.systemFont(ofSize: 28, weight: .bold)
        ]
        UINavigationBar.appearance().standardAppearance = navAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navAppearance
        UINavigationBar.appearance().compactAppearance = navAppearance
        UINavigationBar.appearance().tintColor = brand
    }
}

#Preview {
    MainTabView()
}
