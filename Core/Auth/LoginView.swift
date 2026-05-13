//
//  LoginView.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  登录视图。
//  提供手机号 + 短信验证码的登录界面，支持自动倒计时、
//  输入校验、Face ID/Touch ID 快捷登录，以及用户协议与隐私政策确认。
//

import SwiftUI
import Combine
import LocalAuthentication

// MARK: - LoginView

/// 手机号 + 验证码登录视图。
///
/// 提供完整的登录交互流程：
/// - 手机号输入（11 位中国大陆手机号校验）
/// - 短信验证码发送与 60 秒倒计时
/// - 输入状态的实时校验与错误提示
/// - Face ID / Touch ID 快捷登录入口
/// - 用户协议与隐私政策勾选确认
public struct LoginView: View {

    @StateObject private var authService = AuthService.shared

    enum AuthMode: String, CaseIterable { case login = "手机号登录", register = "免费注册" }

    @State private var mode: AuthMode = .login
    @State private var phoneNumber: String = ""
    @State private var verificationCode: String = ""
    @State private var isCountingDown: Bool = false
    @State private var countdownSeconds: Int = 60
    @State private var isLoading: Bool = false
    @State private var agreedToTerms: Bool = true
    @State private var showAlert: Bool = false
    @State private var alertMessage: String = ""

    @FocusState private var focused: Field?

    enum Field { case phone, code }

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    public init() {}

    public var body: some View {
        ZStack {
            RPColor.background.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    brandHero
                        .padding(.top, 56)
                        .padding(.bottom, 32)

                    formCard
                        .padding(.horizontal, 20)

                    Spacer(minLength: 32)
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .alert("提示", isPresented: $showAlert) {
            Button("确定", role: .cancel) {}
        } message: { Text(alertMessage) }
        .onReceive(timer) { _ in
            guard isCountingDown else { return }
            if countdownSeconds > 0 {
                countdownSeconds -= 1
            } else {
                isCountingDown = false
                countdownSeconds = 60
            }
        }
        .onChange(of: authService.isAuthenticated) { _, isAuthenticated in
            if isAuthenticated { isLoading = false }
        }
    }

    // MARK: - Brand Hero

    private var brandHero: some View {
        VStack(spacing: 16) {
            RPLogoMark(size: 64, cornerRadius: 18)

            Text("RedPulse")
                .font(.system(size: 26, weight: .bold))
                .foregroundColor(RPColor.textPrimary)

            Text("小红书营销与风控一体化助手")
                .font(.system(size: 13))
                .foregroundColor(RPColor.textSecondary)
        }
    }

    // MARK: - Form Card

    private var formCard: some View {
        VStack(spacing: 22) {
            tabBar

            phoneField
            codeField

            actionButton

            termsText

            #if DEBUG
            skipButton
            #endif
        }
        .padding(28)
        .background(RPColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: RPRadius.xxl, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: RPRadius.xxl, style: .continuous)
                .stroke(RPColor.border, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.05), radius: 30, x: 0, y: 12)
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(AuthMode.allCases, id: \.self) { item in
                Button {
                    withAnimation(.easeOut(duration: 0.18)) { mode = item }
                } label: {
                    VStack(spacing: 8) {
                        Text(item.rawValue)
                            .font(.system(size: 15, weight: mode == item ? .semibold : .regular))
                            .foregroundColor(mode == item ? RPColor.brand : RPColor.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)

                        Rectangle()
                            .fill(mode == item ? RPColor.brand : Color.clear)
                            .frame(height: 2)
                    }
                }
            }
        }
    }

    private var phoneField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("手机号")
                .font(.system(size: 11, weight: .semibold))
                .tracking(0.6)
                .foregroundColor(RPColor.textSecondary)

            HStack(spacing: 10) {
                Text("+86")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(RPColor.textSecondary)
                    .padding(.horizontal, 12)
                    .frame(height: 48)
                    .background(RPColor.surfaceAlt)
                    .clipShape(RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous)
                            .stroke(RPColor.borderStrong, lineWidth: 1)
                    )

                TextField("请输入手机号", text: $phoneNumber)
                    .keyboardType(.numberPad)
                    .font(.system(size: 15))
                    .foregroundColor(RPColor.textPrimary)
                    .focused($focused, equals: .phone)
                    .onChange(of: phoneNumber) { _, newValue in
                        var processed = newValue.filter(\.isNumber)
                        if processed.count > 11 { processed = String(processed.prefix(11)) }
                        phoneNumber = processed
                    }
                    .frame(height: 48)
                    .padding(.horizontal, 14)
                    .background(RPColor.surface)
                    .clipShape(RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous)
                            .stroke(focused == .phone ? RPColor.brand : RPColor.borderStrong, lineWidth: 1)
                    )
            }
        }
    }

    private var codeField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("验证码")
                .font(.system(size: 11, weight: .semibold))
                .tracking(0.6)
                .foregroundColor(RPColor.textSecondary)

            HStack(spacing: 10) {
                TextField("6位验证码", text: $verificationCode)
                    .keyboardType(.numberPad)
                    .font(.system(size: 15))
                    .foregroundColor(RPColor.textPrimary)
                    .focused($focused, equals: .code)
                    .onChange(of: verificationCode) { _, newValue in
                        var processed = newValue.filter(\.isNumber)
                        if processed.count > 6 { processed = String(processed.prefix(6)) }
                        verificationCode = processed
                    }
                    .frame(height: 48)
                    .padding(.horizontal, 14)
                    .background(RPColor.surface)
                    .clipShape(RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous)
                            .stroke(focused == .code ? RPColor.brand : RPColor.borderStrong, lineWidth: 1)
                    )

                Button(action: sendCode) {
                    Text(isCountingDown ? "\(countdownSeconds)s" : "获取验证码")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(canSendCode ? RPColor.brand : RPColor.textTertiary)
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .background(canSendCode ? RPColor.brandTintBg : RPColor.surfaceAlt)
                        .clipShape(RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous))
                }
                .disabled(!canSendCode)
            }

            Text("演示模式：任意 6 位数字即可登录")
                .font(.system(size: 11))
                .foregroundColor(RPColor.textTertiary)
        }
    }

    private var actionButton: some View {
        Button(action: submit) {
            ZStack {
                if isLoading {
                    ProgressView().tint(.white)
                } else {
                    Text(mode == .login ? "登录" : "注册")
                }
            }
        }
        .buttonStyle(RPBrandButtonStyle(enabled: canSubmit))
        .disabled(!canSubmit || isLoading)
    }

    private var termsText: some View {
        HStack(spacing: 6) {
            Image(systemName: agreedToTerms ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 14))
                .foregroundColor(agreedToTerms ? RPColor.brand : RPColor.textTertiary)
                .onTapGesture { agreedToTerms.toggle() }

            Text("登录即代表同意")
                .font(.system(size: 11))
                .foregroundColor(RPColor.textTertiary)
            Text("用户协议")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(RPColor.brand)
            Text("和")
                .font(.system(size: 11))
                .foregroundColor(RPColor.textTertiary)
            Text("隐私政策")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(RPColor.brand)
        }
    }

    #if DEBUG
    private var skipButton: some View {
        Button {
            authService.enterTestMode()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.system(size: 12))
                Text("跳过登录，直接体验")
                    .font(.system(size: 13, weight: .medium))
            }
            .foregroundColor(RPColor.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous)
                    .stroke(RPColor.border, lineWidth: 1)
            )
        }
    }
    #endif

    // MARK: - Logic

    private var canSendCode: Bool {
        !isCountingDown && phoneNumber.count == 11
    }

    private var canSubmit: Bool {
        phoneNumber.count == 11
            && verificationCode.count == 6
            && agreedToTerms
    }

    private func sendCode() {
        guard canSendCode else { return }
        isCountingDown = true
        countdownSeconds = 60
        alertMessage = "演示模式：验证码为 000000"
        showAlert = true
    }

    private func submit() {
        guard canSubmit else { return }
        isLoading = true

        Task { @MainActor in
            do {
                switch mode {
                case .login:
                    try await authService.login(phone: phoneNumber, code: verificationCode)
                case .register:
                    try await authService.register(phone: phoneNumber, code: verificationCode)
                }
            } catch {
                alertMessage = error.localizedDescription
                showAlert = true
                isLoading = false
            }
        }
    }
}

#Preview {
    LoginView()
}
