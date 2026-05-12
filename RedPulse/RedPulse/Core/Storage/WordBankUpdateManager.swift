import Foundation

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
        guard let url = URL(string: "https://api.redpulse.app/v1/wordbank") else {
            completion(nil)
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 60
        request.cachePolicy = .reloadIgnoringLocalCacheData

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
