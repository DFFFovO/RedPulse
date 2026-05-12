import SwiftUI
import LocalAuthentication

public struct LoginView: View {

    @StateObject private var authService = AuthService.shared

    @State private var phoneNumber: String = ""
    @State private var verificationCode: String = ""
    @State private var isCountingDown: Bool = false
    @State private var countdownSeconds: Int = 60
    @State private var isLoading: Bool = false
    @State private var agreedToTerms: Bool = false
    @State private var useFaceID: Bool = false
    @State private var showAlert: Bool = false
    @State private var alertMessage: String = ""

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                headerSection
                    .padding(.top, 60)

                formSection
                    .padding(.top, 48)

                termsSection
                    .padding(.top, 32)

                faceIDSection
                    .padding(.top, 20)

                loginButton
                    .padding(.top, 32)

                Spacer()
            }
            .padding(.horizontal, 32)
        }
        .background(Color(.systemBackground))
        .ignoresSafeArea(.keyboard)
        .alert("提示", isPresented: $showAlert) {
            Button("确定", role: .cancel) {}
        } message: {
            Text(alertMessage)
        }
        .onReceive(timer) { _ in
            if isCountingDown {
                if countdownSeconds > 0 {
                    countdownSeconds -= 1
                } else {
                    isCountingDown = false
                    countdownSeconds = 60
                }
            }
        }
        .onChange(of: authService.isAuthenticated) { _, isAuthenticated in
            if isAuthenticated {
                isLoading = false
            }
        }
    }

    private var headerSection: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 64))
                .foregroundColor(.accentColor)

            Text("RedPulse")
                .font(.largeTitle)
                .fontWeight(.bold)

            Text("欢迎回来")
                .font(.title3)
                .foregroundColor(.secondary)
        }
    }

    private var formSection: some View {
        VStack(spacing: 20) {
            phoneField
            codeField
        }
    }

    private var phoneField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("手机号")
                .font(.subheadline)
                .foregroundColor(.secondary)

            TextField("请输入11位手机号码", text: $phoneNumber)
                .keyboardType(.numberPad)
                .font(.body)
                .onChange(of: phoneNumber) { _, newValue in
                    var processed = newValue.filter(\.isNumber)
                    if processed.count > 11 { processed = String(processed.prefix(11)) }
                    phoneNumber = processed
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .cornerRadius(12)
        }
    }

    private var codeField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("验证码")
                .font(.subheadline)
                .foregroundColor(.secondary)

            HStack(spacing: 12) {
                TextField("请输入6位验证码", text: $verificationCode)
                    .keyboardType(.numberPad)
                    .font(.body)
                    .onChange(of: verificationCode) { _, newValue in
                        var processed = newValue.filter(\.isNumber)
                        if processed.count > 6 { processed = String(processed.prefix(6)) }
                        verificationCode = processed
                    }
                    .padding()
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(12)

                Button(action: sendCode) {
                    Text(isCountingDown ? "\(countdownSeconds)s" : "获取验证码")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(isCountingDown ? .secondary : .accentColor)
                        .frame(minWidth: 80)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(isCountingDown ? Color.secondary.opacity(0.3) : Color.accentColor.opacity(0.3), lineWidth: 1)
                        )
                }
                .disabled(isCountingDown || phoneNumber.count != 11)
            }
        }
    }

    private var termsSection: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: agreedToTerms ? "checkmark.square.fill" : "square")
                .font(.title3)
                .foregroundColor(agreedToTerms ? .accentColor : .secondary)
                .onTapGesture {
                    agreedToTerms.toggle()
                }

            Text("我已阅读并同意《用户协议》和《隐私政策》")
                .font(.footnote)
                .foregroundColor(.secondary)
                .onTapGesture {
                    agreedToTerms.toggle()
                }

            Spacer()
        }
    }

    private var faceIDSection: some View {
        HStack(spacing: 12) {
            Image(systemName: "faceid")
                .font(.title3)
                .foregroundColor(.secondary)

            Text("使用Face ID登录")
                .font(.subheadline)
                .foregroundColor(.secondary)

            Spacer()

            Toggle("", isOn: $useFaceID)
                .labelsHidden()
        }
    }

    private var loginButton: some View {
        Button(action: login) {
            ZStack {
                if isLoading {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                } else {
                    Text("登录")
                        .font(.headline)
                        .fontWeight(.semibold)
                }
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(canLogin ? Color.accentColor : Color.secondary.opacity(0.3))
            .cornerRadius(26)
        }
        .disabled(!canLogin || isLoading)
    }

    private var canLogin: Bool {
        phoneNumber.count == 11
            && verificationCode.count == 6
            && agreedToTerms
    }

    private func sendCode() {
        guard phoneNumber.count == 11 else { return }
        isCountingDown = true
        countdownSeconds = 60
        alertMessage = "演示模式：验证码为 000000"
        showAlert = true
    }

    private func login() {
        guard canLogin else { return }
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
