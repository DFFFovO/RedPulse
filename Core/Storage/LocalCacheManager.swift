import Foundation
import CryptoKit

final class LocalCacheManager {
    static let shared = LocalCacheManager()

    private let maxCacheSize: Int64 = 500 * 1024 * 1024
    private let evictionTargetSize: Int64 = 400 * 1024 * 1024
    private let cacheDirectory: URL
    private let queue: DispatchQueue
    private let fileManager: FileManager

    private init() {
        self.fileManager = FileManager.default
        self.queue = DispatchQueue(label: "com.redpulse.cache", qos: .utility, attributes: .concurrent)

        let cachesDir = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first!
        self.cacheDirectory = cachesDir.appendingPathComponent("com.redpulse.imagecache", isDirectory: true)

        try? fileManager.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
    }

    func cacheImage(data: Data, forKey key: String) {
        queue.async(flags: .barrier) {
            let filename = self.filename(for: key)
            let fileURL = self.cacheDirectory.appendingPathComponent(filename)

            do {
                try data.write(to: fileURL, options: .atomic)
                try self.fileManager.setAttributes([.modificationDate: Date()], ofItemAtPath: fileURL.path)
                self.enforceCacheLimit()
            } catch {
                print("图片缓存写入失败：\(error.localizedDescription)")
            }
        }
    }

    func getImage(forKey key: String) -> Data? {
        queue.sync {
            let filename = self.filename(for: key)
            let fileURL = self.cacheDirectory.appendingPathComponent(filename)

            guard fileManager.fileExists(atPath: fileURL.path) else {
                return nil
            }

            do {
                try fileManager.setAttributes([.modificationDate: Date()], ofItemAtPath: fileURL.path)
                return try Data(contentsOf: fileURL)
            } catch {
                return nil
            }
        }
    }

    func clearCache() {
        queue.async(flags: .barrier) {
            do {
                let contents = try self.fileManager.contentsOfDirectory(
                    at: self.cacheDirectory,
                    includingPropertiesForKeys: nil
                )
                for fileURL in contents {
                    try? self.fileManager.removeItem(at: fileURL)
                }
            } catch {
                print("缓存清理失败：\(error.localizedDescription)")
            }
        }
    }

    func cacheSize() -> Int64 {
        queue.sync {
            calculateCacheSize()
        }
    }

    private func filename(for key: String) -> String {
        let hash = Insecure.SHA256.hash(data: Data(key.utf8))
        let hashString = hash.map { String(format: "%02x", $0) }.joined()
        return hashString
    }

    private func calculateCacheSize() -> Int64 {
        guard let contents = try? fileManager.contentsOfDirectory(
            at: cacheDirectory,
            includingPropertiesForKeys: [.fileSizeKey]
        ) else {
            return 0
        }

        var totalSize: Int64 = 0
        for fileURL in contents {
            let attributes = try? fileManager.attributesOfItem(atPath: fileURL.path)
            totalSize += (attributes?[.size] as? Int64) ?? 0
        }
        return totalSize
    }

    private func enforceCacheLimit() {
        let currentSize = calculateCacheSize()
        guard currentSize > maxCacheSize else { return }

        guard let contents = try? fileManager.contentsOfDirectory(
            at: cacheDirectory,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey]
        ) else {
            return
        }

        let sortedFiles = contents
            .compactMap { url -> (url: URL, date: Date, size: Int64)? in
                guard let attributes = try? fileManager.attributesOfItem(atPath: url.path),
                      let modDate = attributes[.modificationDate] as? Date,
                      let fileSize = attributes[.size] as? Int64 else {
                    return nil
                }
                return (url, modDate, fileSize)
            }
            .sorted { $0.date < $1.date }

        var sizeToDelete = currentSize - evictionTargetSize
        for file in sortedFiles where sizeToDelete > 0 {
            try? fileManager.removeItem(at: file.url)
            sizeToDelete -= file.size
        }
    }
}
