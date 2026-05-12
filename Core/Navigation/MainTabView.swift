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
                Label("产品库", systemImage: "shippingbox")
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
                Label("监控", systemImage: "bell.badge")
            }
            .tag(2)

            NavigationStack {
                DataDashboardView()
            }
            .tabItem {
                Label("数据", systemImage: "chart.bar")
            }
            .tag(3)
        }
        .onAppear {
            setupTabBarAppearance()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("DeepLinkNotification"))) { notification in
            if let url = notification.object as? URL {
                deepLinkHandler.handleDeepLink(url)
            }
        }
        .onChange(of: deepLinkHandler.pendingAction) { _, action in
            guard let action = action else { return }
            switch action {
            case .product:
                selectedTab = 0
            case .creation:
                selectedTab = 1
            case .alert:
                selectedTab = 2
            case .dashboard:
                selectedTab = 3
            }
            deepLinkHandler.consumePendingAction()
        }
        .tint(.orange)
    }

    private func setupTabBarAppearance() {
        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }
}

#Preview {
    MainTabView()
}
