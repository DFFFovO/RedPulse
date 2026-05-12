import SwiftUI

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
