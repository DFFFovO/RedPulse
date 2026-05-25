//
//  RedPulseApp.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  应用程序入口文件。
//  负责初始化 SwiftData 模型容器、注册自定义 ValueTransformer，
//  并通过 AppDelegate 桥接处理推送通知与后台任务。
//

import SwiftUI
import SwiftData

// MARK: - App Entry Point

/// RedPulse 应用的主入口。
///
/// 使用 `@main` 标注为 SwiftUI 生命周期的启动点，
/// 负责以下核心职责：
/// - 注册 `HashtagsValueTransformer` 以支持 `[String]` 数组在 SwiftData 中的持久化
/// - 构建 `ModelContainer`，管理 `ProductModel`、`DraftModel`、`AlertCacheModel` 三个数据模型
/// - 通过 `@UIApplicationDelegateAdaptor` 桥接 `AppDelegate`，处理 APNs 与后台刷新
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

    init() {
        Task {
            #if DEBUG
            let baseURL = URL(string: "http://localhost:8000")!
            #else
            let baseURL = URL(string: "http://114.55.97.114")!
            #endif
            await APIClient.shared.configure(
                with: Config(baseURL: baseURL),
                tokenProvider: AuthService.shared
            )
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }
}
