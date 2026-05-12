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
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                showLaunchScreen = false
            }
        }
    }

    private var launchScreen: some View {
        VStack(spacing: 16) {
            Image(systemName: "heart.circle.fill")
                .resizable()
                .frame(width: 80, height: 80)
                .foregroundColor(.red)

            Text("RedPulse")
                .font(.largeTitle)
                .fontWeight(.bold)

            ProgressView()
                .padding(.top, 8)
        }
    }
}
