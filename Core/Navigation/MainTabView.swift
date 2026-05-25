//
//  MainTabView.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  主 Tab 导航视图（移动端）。
//  管理五个核心功能模块：产品库、创作、监控、草稿箱、我的。
//

import SwiftUI

// MARK: - MainTabView

struct MainTabView: View {
    @State private var selectedTab: Int = 0
    @StateObject private var deepLinkHandler = DeepLinkHandler()

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                ProductLibraryView()
            }
            .tabItem {
                Label("产品库", systemImage: "archivebox.fill")
            }
            .tag(0)

            NavigationStack {
                SimpleGeneratorView()
            }
            .tabItem {
                Label("极简生成", systemImage: "wand.and.sparkles")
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
                DraftListView()
            }
            .tabItem {
                Label("草稿箱", systemImage: "doc.text.fill")
            }
            .tag(3)

            NavigationStack {
                ProfileView()
            }
            .tabItem {
                Label("我的", systemImage: "person.fill")
            }
            .tag(4)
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
            case .alert:     selectedTab = 2
            case .creation:  selectedTab = 1
            case .product:   selectedTab = 0
            case .dashboard: selectedTab = 2
            }
            deepLinkHandler.consumePendingAction()
        }
        .tint(RPColor.brand)
    }

    private func setupAppearance() {
        let brand = UIColor(RPColor.brand)
        let textSecondary = UIColor(RPColor.textSecondary)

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
