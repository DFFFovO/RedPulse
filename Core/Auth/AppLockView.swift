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
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "lock.shield.fill")
                .font(.system(size: 72))
                .foregroundColor(.accentColor)

            Text("RedPulse")
                .font(.largeTitle)
                .fontWeight(.bold)

            Text("请验证身份继续使用")
                .font(.headline)
                .foregroundColor(.secondary)

            Spacer()

            if showFallback {
                VStack(spacing: 16) {
                    Text("多次验证失败")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    Button(action: logout) {
                        Text("使用密码登录")
                            .font(.headline)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                            .frame(maxWidth: 240)
                            .frame(height: 48)
                            .background(Color.accentColor)
                            .cornerRadius(24)
                    }
                }
            } else {
                Button(action: authenticate) {
                    Image(systemName: "faceid")
                        .font(.system(size: 48))
                        .foregroundColor(.accentColor)
                }
                .disabled(isAuthenticating)

                Text("点击上方图标进行Face ID验证")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()
                .frame(height: 60)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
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
