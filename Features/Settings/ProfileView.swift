//
//  ProfileView.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  个人中心视图（移动端）。
//  展示用户信息卡片，并提供账号设置、帮助中心、意见反馈的导航入口。
//

import SwiftUI

// MARK: - ProfileView

struct ProfileView: View {
    @StateObject private var authService = AuthService.shared
    @State private var showLogoutAlert = false

    var body: some View {
        ZStack {
            RPColor.background.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    profileCard
                        .padding(.horizontal, 16)
                        .padding(.top, 12)

                    menuSection
                        .padding(.horizontal, 16)

                    // 退出登录按钮
                    Button(action: { showLogoutAlert = true }) {
                        Text("退出登录")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(RPColor.danger)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(RPColor.danger.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous)
                                    .stroke(RPColor.danger.opacity(0.2), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                    Spacer(minLength: 40)
                }
            }
        }
        .navigationTitle("我的")
        .alert("确认退出登录", isPresented: $showLogoutAlert) {
            Button("取消", role: .cancel) {}
            Button("退出", role: .destructive) {
                authService.logout()
            }
        } message: {
            Text("退出后需要重新登录才能使用。")
        }
    }

    // MARK: - Profile Card

    private var profileCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(RPColor.brandGradient)
                    .frame(width: 56, height: 56)
                Text(String(authService.user?.nickname?.prefix(1) ?? "U"))
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(authService.user?.nickname ?? "用户")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(RPColor.textPrimary)

                Text("专业版 · 30天有效")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(RPColor.brand)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(RPColor.brand.opacity(0.1))
                    .clipShape(Capsule())
            }

            Spacer()
        }
        .padding(16)
        .background(RPColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous)
                .stroke(RPColor.border, lineWidth: 1)
        )
    }

    // MARK: - Menu Section

    private var menuSection: some View {
        VStack(spacing: 0) {
            NavigationLink(destination: AccountSettingsView()) {
                menuRow(icon: "gearshape", title: "账号设置")
            }
            .buttonStyle(.plain)

            Divider().padding(.leading, 52)

            NavigationLink(destination: HelpCenterView()) {
                menuRow(icon: "questionmark.circle", title: "帮助中心")
            }
            .buttonStyle(.plain)

            Divider().padding(.leading, 52)

            NavigationLink(destination: FeedbackView()) {
                menuRow(icon: "message", title: "意见反馈")
            }
            .buttonStyle(.plain)
        }
        .background(RPColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous)
                .stroke(RPColor.border, lineWidth: 1)
        )
    }

    private func menuRow(icon: String, title: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundColor(RPColor.textSecondary)
                .frame(width: 28)

            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(RPColor.textPrimary)

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(RPColor.textTertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 15)
    }
}

// MARK: - AccountSettingsView

struct AccountSettingsView: View {
    @StateObject private var authService = AuthService.shared
    @State private var isNotificationOn: Bool = true
    @State private var showLogoutAlert = false

    private let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"

    var body: some View {
        ZStack {
            RPColor.background.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    // 个人信息
                    settingsCard {
                        settingsRow(title: "头像") {
                            ZStack {
                                Circle()
                                    .fill(RPColor.brandGradient)
                                    .frame(width: 36, height: 36)
                                Text(String(authService.user?.nickname?.prefix(1) ?? "U"))
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                            }
                        }

                        Divider().padding(.leading, 16)

                        settingsRow(title: "昵称") {
                            Text(authService.user?.nickname ?? "用户")
                                .font(.system(size: 14))
                                .foregroundColor(RPColor.textSecondary)
                        }

                        Divider().padding(.leading, 16)

                        settingsRow(title: "修改密码") {
                            EmptyView()
                        }
                    }

                    // 系统设置
                    settingsCard {
                        HStack {
                            Text("新消息通知")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(RPColor.textPrimary)
                            Spacer()
                            Toggle("", isOn: $isNotificationOn)
                                .tint(RPColor.brand)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)

                        Divider().padding(.leading, 16)

                        settingsRow(title: "清除缓存") {
                            Text("12.5 MB")
                                .font(.system(size: 14))
                                .foregroundColor(RPColor.textSecondary)
                        }

                        Divider().padding(.leading, 16)

                        settingsRow(title: "版本更新") {
                            HStack(spacing: 6) {
                                Text("v\(appVersion)")
                                    .font(.system(size: 14))
                                    .foregroundColor(RPColor.textSecondary)
                                Circle()
                                    .fill(RPColor.brand)
                                    .frame(width: 7, height: 7)
                            }
                        }
                    }

                    // 退出登录
                    Button(action: { showLogoutAlert = true }) {
                        Text("退出登录")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(RPColor.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(RPColor.surface)
                            .clipShape(RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous)
                                    .stroke(RPColor.border, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 16)
                }
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
        }
        .navigationTitle("账号设置")
        .navigationBarTitleDisplayMode(.inline)
        .alert("退出登录", isPresented: $showLogoutAlert) {
            Button("取消", role: .cancel) {}
            Button("退出", role: .destructive) { authService.logout() }
        } message: {
            Text("退出后需要重新登录才能使用。")
        }
    }

    private func settingsCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            content()
        }
        .background(RPColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: RPRadius.xl, style: .continuous)
                .stroke(RPColor.border, lineWidth: 1)
        )
        .padding(.horizontal, 16)
    }

    private func settingsRow<T: View>(title: String, @ViewBuilder trailing: () -> T) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(RPColor.textPrimary)
            Spacer()
            trailing()
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(RPColor.textTertiary)
                .padding(.leading, 4)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}

#Preview {
    NavigationStack {
        ProfileView()
    }
}
