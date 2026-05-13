//
//  ProfileView.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  用户设置与个人中心视图。
//  展示用户信息、账号安全选项（应用锁/删除账号）、
//  会员信息、帮助中心和反馈入口，以及退出登录功能。
//

import SwiftUI

// MARK: - ProfileView

/// 用户设置与个人中心视图。
///
/// 页面分为四个区块：
/// - **用户信息**：头像、昵称、手机号，点击进入账号管理
/// - **账号安全**：修改昵称、修改手机号、应用锁开关、删除账号
/// - **会员信息**：当前套餐、剩余生成次数、到期时间
/// - **其他**：帮助中心、意见反馈、关于、退出登录
struct ProfileView: View {
    @StateObject private var authService = AuthService.shared
    @State private var showLogoutAlert = false
    @State private var showDeleteAccountAlert = false
    @State private var deleteConfirmationText = ""
    @State private var showDeleteConfirmSheet = false
    @State private var isAppLockEnabled: Bool = KeychainManager.loadAppLockEnabled()
    @State private var showToast = false
    @State private var toastMessage = ""

    private let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"

    var body: some View {
        NavigationStack {
            List {
                userInfoSection
                accountSecuritySection
                membershipSection
                otherSection
            }
            .scrollContentBackground(.hidden)
            .background(RPColor.background)
            .tint(RPColor.brand)
            .navigationTitle("设置")
            .alert("退出登录", isPresented: $showLogoutAlert) {
                Button("取消", role: .cancel) {}
                Button("退出", role: .destructive) {
                    performLogout()
                }
            } message: {
                Text("确定要退出登录吗？退出后需要重新登录才能使用。")
            }
            .alert("删除账号", isPresented: $showDeleteAccountAlert) {
                Button("取消", role: .cancel) {}
                Button("确认删除", role: .destructive) {
                    showDeleteConfirmSheet = true
                }
            } message: {
                Text("删除账号后，所有数据将被永久清除且无法恢复，确定要继续吗？")
            }
            .sheet(isPresented: $showDeleteConfirmSheet) {
                deleteAccountSheet
            }
            .overlay(alignment: .bottom) {
                if showToast {
                    toastView
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .padding(.bottom, 40)
                }
            }
            .animation(.easeInOut(duration: 0.3), value: showToast)
        }
    }

    private var userInfoSection: some View {
        Section {
            NavigationLink {
                AccountSettingsView()
            } label: {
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
                        HStack(spacing: 8) {
                            Text(authService.user?.nickname ?? "用户")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(RPColor.textPrimary)

                            RPBadge(text: "基础会员", kind: .brand)
                        }

                        Text(authService.user?.phone ?? "")
                            .font(.system(size: 13))
                            .foregroundColor(RPColor.textSecondary)
                    }

                    Spacer()
                }
                .padding(.vertical, 6)
            }
            .listRowBackground(RPColor.surface)
        }
    }

    private var accountSecuritySection: some View {
        Section("账号安全") {
            NavigationLink("修改昵称") { Text("即将上线，敬请期待") }
                .disabled(true)
                .listRowBackground(RPColor.surface)

            NavigationLink("修改手机号") { Text("即将上线，敬请期待") }
                .disabled(true)
                .listRowBackground(RPColor.surface)

            HStack {
                Text("应用锁")
                    .foregroundColor(RPColor.textPrimary)
                Spacer()
                Toggle("", isOn: $isAppLockEnabled)
                    .tint(RPColor.brand)
                    .onChange(of: isAppLockEnabled) { _, newValue in
                        _ = KeychainManager.saveAppLockEnabled(newValue)
                    }
            }
            .listRowBackground(RPColor.surface)

            Button(action: { showDeleteAccountAlert = true }) {
                HStack {
                    Text("删除账号")
                        .foregroundColor(RPColor.danger)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundColor(RPColor.textTertiary)
                }
            }
            .listRowBackground(RPColor.surface)
        }
    }

    private var membershipSection: some View {
        Section("会员信息") {
            infoRow(label: "当前套餐", value: "基础版")
            infoRow(label: "剩余生成次数", value: "48 次")
            infoRow(label: "到期时间", value: "2026-12-31")
        }
    }

    private var otherSection: some View {
        Section("其他") {
            NavigationLink("帮助中心") { HelpCenterView() }
                .listRowBackground(RPColor.surface)

            NavigationLink("意见反馈") { FeedbackView() }
                .listRowBackground(RPColor.surface)

            HStack {
                Text("关于 RedPulse")
                    .foregroundColor(RPColor.textPrimary)
                Spacer()
                Text("v\(appVersion)")
                    .font(.subheadline)
                    .foregroundColor(RPColor.textSecondary)
            }
            .listRowBackground(RPColor.surface)

            Button(action: { showLogoutAlert = true }) {
                HStack {
                    Spacer()
                    Text("退出登录")
                        .foregroundColor(RPColor.danger)
                    Spacer()
                }
            }
            .listRowBackground(RPColor.surface)
        }
    }

    private var deleteAccountSheet: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 50))
                    .foregroundColor(RPColor.danger)

                Text("删除账号确认")
                    .font(.title2)
                    .fontWeight(.bold)

                Text("此操作不可撤销，所有数据将被永久清除。\n请输入验证码确认删除。")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)

                TextField("请输入验证码", text: $deleteConfirmationText)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(.numberPad)
                    .frame(maxWidth: 260)

                Button(action: {
                    performDeleteAccount()
                }) {
                    Text("确认删除")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: 260)
                        .frame(height: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(deleteConfirmationText.isEmpty ? RPColor.textTertiary.opacity(0.4) : RPColor.danger)
                        )
                }
                .disabled(deleteConfirmationText.isEmpty)

                Spacer()
            }
            .padding(.top, 40)
            .navigationTitle("验证身份")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") {
                        showDeleteConfirmSheet = false
                    }
                }
            }
        }
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .foregroundColor(RPColor.textPrimary)
            Spacer()
            Text(value)
                .font(.subheadline)
                .foregroundColor(RPColor.textSecondary)
        }
        .listRowBackground(RPColor.surface)
    }

    private var toastView: some View {
        Text(toastMessage)
            .font(.system(size: 14, weight: .medium))
            .foregroundColor(.white)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(Capsule().fill(Color.black.opacity(0.8)))
    }

    private func performLogout() {
        authService.logout()
    }

    private func performDeleteAccount() {
        guard !deleteConfirmationText.isEmpty else { return }
        Task {
            do {
                try await authService.deleteAccount(verificationCode: deleteConfirmationText)
                showDeleteConfirmSheet = false
                showToastMessage("账号已删除")
            } catch {
                showToastMessage(error.localizedDescription)
            }
        }
    }

    private func showToastMessage(_ message: String) {
        toastMessage = message
        showToast = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            showToast = false
        }
    }
}

private struct AccountSettingsView: View {
    @StateObject private var authService = AuthService.shared

    var body: some View {
        List {
            Section {
                HStack(spacing: 16) {
                    Image(systemName: "person.circle.fill")
                        .resizable()
                        .frame(width: 64, height: 64)
                        .foregroundColor(RPColor.brand)
                        .clipShape(Circle())

                    VStack(alignment: .leading, spacing: 4) {
                        Text(authService.user?.nickname ?? "用户")
                            .font(.title3)
                            .fontWeight(.semibold)
                        Text(authService.user?.phone ?? "")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.vertical, 8)
            }

            Section("个人信息") {
                NavigationLink("修改昵称") {

                }
                .disabled(true)

                NavigationLink("修改手机号") {

                }
                .disabled(true)
            }

            Section("安全设置") {
                HStack {
                    Text("应用锁")
                    Spacer()
                    Toggle("", isOn: .constant(false))
                        .tint(RPColor.brand)
                }
            }
        }
        .navigationTitle("账号管理")
    }
}

#Preview {
    ProfileView()
}
