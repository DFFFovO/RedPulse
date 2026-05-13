//
//  ContentView.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  根视图控制器。
//  根据认证状态在启动屏、登录页、主页之间自动切换路由。
//

import SwiftUI

// MARK: - ContentView

/// 应用的根视图，负责全局路由分发。
///
/// 根据 `AuthService.isAuthenticated` 状态，在三种视图间自动切换：
/// 1. **启动屏（LaunchScreen）**：显示品牌 Logo 和加载指示器，延迟 0.6s 后消失
/// 2. **登录页（LoginView）**：未认证时展示手机号 + 验证码登录界面
/// 3. **主页（MainTabView）**：已认证后展示底部 Tab 导航的核心功能区
struct ContentView: View {
    @StateObject private var authService = AuthService.shared
    @State private var showLaunchScreen = true

    var body: some View {
        Group {
            if showLaunchScreen {
                launchScreen
            } else if authService.isAuthenticated {
                MainTabView()
            } else {
                LoginView()
            }
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                showLaunchScreen = false
            }
        }
    }

    private var launchScreen: some View {
        ZStack {
            RPColor.background.ignoresSafeArea()

            VStack(spacing: 20) {
                RPLogoMark(size: 84, cornerRadius: 22)

                VStack(spacing: 6) {
                    Text("RedPulse")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(RPColor.textPrimary)

                    Text("小红书营销与风控一体化助手")
                        .font(.system(size: 13))
                        .foregroundColor(RPColor.textSecondary)
                }

                ProgressView()
                    .tint(RPColor.brand)
                    .padding(.top, 8)
            }
        }
    }
}
