import SwiftUI
import SwiftData

@main
struct RedPulseApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    private let sharedModelContainer: ModelContainer = {
        // Transformers MUST be registered before the ModelContainer opens the store,
        // because @Attribute(.transformable(by:)) is resolved during schema validation.
        HashtagsValueTransformer.register()

        let schema = Schema([
            ProductModel.self,
            DraftModel.self,
            AlertCacheModel.self
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            #if DEBUG
            print("⚠️ ModelContainer init failed: \(error). Wiping old store and retrying.")
            #endif

            // Migration failed — clear the underlying SwiftData store files and rebuild.
            let appSupport = URL.applicationSupportDirectory
            let candidates = [
                "default.store", "default.store-shm", "default.store-wal"
            ]
            for name in candidates {
                let url = appSupport.appendingPathComponent(name)
                try? FileManager.default.removeItem(at: url)
            }

            do {
                return try ModelContainer(for: schema, configurations: [config])
            } catch {
                // Last resort: in-memory container so the app at least launches.
                #if DEBUG
                print("⚠️ Rebuild failed: \(error). Falling back to in-memory store.")
                #endif
                let memoryConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
                return try! ModelContainer(for: schema, configurations: [memoryConfig])
            }
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }
}
