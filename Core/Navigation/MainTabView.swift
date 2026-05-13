//
//  MainTabView.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  主 Tab 导航视图。
//  管理应用的四个核心功能模块（产品库、创作、监控、数据），
//  并响应深链接通知实现跨 Tab 页面跳转。
//

import SwiftUI

// MARK: - MainTabView

/// 应用的主导航容器，使用 `TabView` 组织四个核心功能模块。
///
/// 底部 Tab 栏包含：
/// - **产品库**（`ProductLibraryView`）：产品信息管理与搜索
/// - **创作**（`ContentGeneratorView`）：AI 文案生成与编辑
/// - **监控**（`RiskDashboardView`）：舆情预警列表与处理
/// - **数据**（`DataDashboardView`）：数据看板与报表导出
///
/// 通过监听 `DeepLinkNotification` 通知，支持从 URL Scheme / Universal Link
/// 跳转到指定 Tab 页面。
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
