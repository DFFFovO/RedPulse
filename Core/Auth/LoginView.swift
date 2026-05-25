//
//  LoginView.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  登录视图。
//  提供手机号 + 短信验证码的登录/注册一体化界面。
//

import SwiftUI
import Combine

// MARK: - LoginView

public struct LoginView: View {

    @StateObject private var authService = AuthService.shared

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
                        .padding(.bottom, 40)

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

            Text("欢迎来到 RedPulse")
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(RPColor.textPrimary)

            Text("让创作更放胆，让增长更稳当。")
                .font(.system(size: 13))
                .foregroundColor(RPColor.textSecondary)
        }
    }

    // MARK: - Form Card

    private var formCard: some View {
        VStack(spacing: 22) {
            phoneField
            codeField
            actionButton
            termsText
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
                    Text(isCountingDown ? "\(countdownSeconds)s后重试" : "获取验证码")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(canSendCode ? RPColor.brand : RPColor.textTertiary)
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .background(canSendCode ? RPColor.brandTintBg : RPColor.surfaceAlt)
                        .clipShape(RoundedRectangle(cornerRadius: RPRadius.md, style: .continuous))
                }
                .disabled(!canSendCode)
            }
        }
    }

    private var actionButton: some View {
        Button(action: submit) {
            ZStack {
                if isLoading {
                    ProgressView().tint(.white)
                } else {
                    Text("登录 / 注册")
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

            Text("我已阅读并同意")
                .font(.system(size: 11))
                .foregroundColor(RPColor.textTertiary)
            Text("《用户协议》")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(RPColor.brand)
            Text("与")
                .font(.system(size: 11))
                .foregroundColor(RPColor.textTertiary)
            Text("《隐私政策》")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(RPColor.brand)
        }
    }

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
        Task { @MainActor in
            do {
                try await authService.sendVerificationCode(phone: phoneNumber)
            } catch {
                alertMessage = error.localizedDescription
                showAlert = true
                isCountingDown = false
                countdownSeconds = 60
            }
        }
    }

    private func submit() {
        guard canSubmit else { return }
        isLoading = true

        Task { @MainActor in
            do {
                try await authService.login(phone: phoneNumber, code: verificationCode)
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
