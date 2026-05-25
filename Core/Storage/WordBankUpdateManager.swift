//
//  WordBankUpdateManager.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  违禁词库更新管理器。
//  定时从服务端拉取最新违禁词库数据，持久化到本地缓存目录，
//  由 AppDelegate 的 BGAppRefreshTask 在后台触发。
//

import Foundation

// MARK: - WordBankUpdateManager

/// 违禁词库更新管理器（单例）。
///
/// 负责管理违禁词库的生命周期：
/// - **版本检查**：通过 `UserDefaults` 记录上次更新时间，每 24 小时检查一次
/// - **数据下载**：从 `api.redpulse.app/v1/wordbank` 拉取最新词库 JSON
/// - **本地持久化**：将词库 JSON 写入 `Caches/wordbank_cache.json`
///
/// - Note: 此管理器使用传统的 completion handler 回调模式，
///   以兼容 `BGAppRefreshTask` 的同步回调要求。
final class WordBankUpdateManager {
    static let shared = WordBankUpdateManager()

    private let lastUpdateKey = "WordBankLastUpdateDate"
    private let wordBankVersionKey = "WordBankVersion"

    private init() {}

    var lastUpdateDate: Date? {
        UserDefaults.standard.object(forKey: lastUpdateKey) as? Date
    }

    var currentVersion: String {
        UserDefaults.standard.string(forKey: wordBankVersionKey) ?? "1.0.0"
    }

    func update(completion: @escaping (Bool) -> Void) {
        checkForUpdate { hasUpdate in
            guard hasUpdate else {
                completion(true)
                return
            }

            self.downloadWordBank { data in
                guard let data = data else {
                    completion(false)
                    return
                }

                self.persistWordBank(data)
                DispatchQueue.main.async {
                    UserDefaults.standard.set(Date(), forKey: self.lastUpdateKey)
                    completion(true)
                }
            }
        }
    }

    private func checkForUpdate(completion: @escaping (Bool) -> Void) {
        guard let lastUpdate = lastUpdateDate else {
            completion(true)
            return
        }

        let calendar = Calendar.current
        let hoursSinceLastUpdate = calendar.dateComponents([.hour], from: lastUpdate, to: Date()).hour ?? 0
        completion(hoursSinceLastUpdate >= 24)
    }

    private func downloadWordBank(completion: @escaping (Data?) -> Void) {
        #if DEBUG
        let baseURL = "http://localhost:8000"
        #else
        let baseURL = "http://114.55.97.114"
        #endif
        guard let url = URL(string: "\(baseURL)/v1/wordbank") else {
            completion(nil)
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 60
        request.cachePolicy = .reloadIgnoringLocalCacheData
        if let token = KeychainManager.loadAccessToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        URLSession.shared.dataTask(with: request) { data, response, error in
            guard let data = data, error == nil,
                  let httpResponse = response as? HTTPURLResponse,
                  httpResponse.statusCode == 200 else {
                completion(nil)
                return
            }
            completion(data)
        }.resume()
    }

    private func persistWordBank(_ data: Data) {
        let cachesDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
        let wordBankURL = cachesDir?.appendingPathComponent("wordbank_cache.json")
        guard let url = wordBankURL else { return }

        try? data.write(to: url, options: .atomic)
    }
}
