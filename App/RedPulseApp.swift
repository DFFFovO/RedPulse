import SwiftUI
import SwiftData

@main
struct RedPulseApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [
            ProductModel.self,
            DraftModel.self,
            AlertCacheModel.self
        ])
    }
}
