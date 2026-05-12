import SwiftUI
import LocalAuthentication

public struct AppLockView: View {

    @StateObject private var authService = AuthService.shared
    @State private var failureCount: Int = 0
    @State private var showFallback: Bool = false
    @State private var isAuthenticating: Bool = false

    private let maxFailures = 5

    public init() {}

    public var body: some View {
        ZStack {
            RPColor.background.ignoresSafeArea()

            VStack(spacing: 22) {
                Spacer()

                RPLogoMark(size: 84, cornerRadius: 22)

                VStack(spacing: 6) {
                    Text("RedPulse")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(RPColor.textPrimary)

                    Text("请验证身份继续使用")
                        .font(.system(size: 14))
                        .foregroundColor(RPColor.textSecondary)
                }

                Spacer()

                if showFallback {
                    VStack(spacing: 14) {
                        Text("多次验证失败")
                            .font(.system(size: 13))
                            .foregroundColor(RPColor.textSecondary)

                        Button(action: logout) {
                            Text("使用密码登录")
                        }
                        .buttonStyle(RPBrandButtonStyle(fullWidth: false, height: 48, radius: 24))
                        .frame(width: 240)
                    }
                } else {
                    Button(action: authenticate) {
                        ZStack {
                            Circle()
                                .fill(RPColor.brandTintBg)
                                .frame(width: 88, height: 88)
                            Image(systemName: "faceid")
                                .font(.system(size: 40))
                                .foregroundColor(RPColor.brand)
                        }
                    }
                    .disabled(isAuthenticating)

                    Text("点击上方图标进行 Face ID 验证")
                        .font(.system(size: 12))
                        .foregroundColor(RPColor.textTertiary)
                }

                Spacer().frame(height: 80)
            }
        }
        .onAppear {
            authenticate()
        }
    }

    private func authenticate() {
        guard !isAuthenticating else { return }
        isAuthenticating = true

        let context = LAContext()
        context.localizedReason = "验证身份以解锁RedPulse"

        var authError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &authError) else {
            if let error = authError {
                print("生物认证不可用: \(error.localizedDescription)")
            }
            showFallback = true
            isAuthenticating = false
            return
        }

        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "验证身份以解锁RedPulse") { success, error in
            DispatchQueue.main.async {
                isAuthenticating = false
                if success {
                    failureCount = 0
                } else {
                    failureCount += 1
                    if failureCount >= maxFailures {
                        showFallback = true
                    }
                }
            }
        }
    }

    private func logout() {
        authService.logout()
    }
}

#Preview {
    AppLockView()
}
