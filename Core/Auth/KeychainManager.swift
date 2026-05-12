import Foundation
import Security

public enum KeychainManager {

    private static let service = "com.redpulse.keychain"
    private static let accessTokenKey = "com.redpulse.accessToken"
    private static let refreshTokenKey = "com.redpulse.refreshToken"

    public static func save(key: String, data: Data) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecValueData as String: data
        ]
        SecItemDelete(query as CFDictionary)
        let status = SecItemAdd(query as CFDictionary, nil)
        return status == errSecSuccess
    }

    public static func load(key: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess else { return nil }
        return result as? Data
    }

    public static func delete(key: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess
    }

    public static func clear() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service
        ]
        SecItemDelete(query as CFDictionary)
    }

    public static func saveAccessToken(_ token: String) -> Bool {
        guard let data = token.data(using: .utf8) else { return false }
        return save(key: accessTokenKey, data: data)
    }

    public static func saveRefreshToken(_ token: String) -> Bool {
        guard let data = token.data(using: .utf8) else { return false }
        return save(key: refreshTokenKey, data: data)
    }

    public static func loadAccessToken() -> String? {
        guard let data = load(key: accessTokenKey) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public static func loadRefreshToken() -> String? {
        guard let data = load(key: refreshTokenKey) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public static func deleteAccessToken() -> Bool {
        return delete(key: accessTokenKey)
    }

    public static func deleteRefreshToken() -> Bool {
        return delete(key: refreshTokenKey)
    }

    private static let userInfoKey = "com.redpulse.userInfo"

    public static func saveUserInfo(_ userInfo: UserInfo) -> Bool {
        guard let data = try? JSONEncoder().encode(userInfo) else { return false }
        return save(key: userInfoKey, data: data)
    }

    public static func loadUserInfo() -> UserInfo? {
        guard let data = load(key: userInfoKey) else { return nil }
        return try? JSONDecoder().decode(UserInfo.self, from: data)
    }

    public static func deleteUserInfo() -> Bool {
        return delete(key: userInfoKey)
    }

    private static let appLockKey = "com.redpulse.appLock"

    public static func saveAppLockEnabled(_ enabled: Bool) -> Bool {
        let data = Data([enabled ? 1 : 0])
        return save(key: appLockKey, data: data)
    }

    public static func loadAppLockEnabled() -> Bool {
        guard let data = load(key: appLockKey) else { return false }
        return data.first == 1
    }

    public static func deleteAppLock() -> Bool {
        return delete(key: appLockKey)
    }

    private static let pushTokenKey = "com.redpulse.pushToken"

    public static func savePushToken(_ token: String) {
        guard let data = token.data(using: .utf8) else { return }
        _ = save(key: pushTokenKey, data: data)
    }

    public static func loadPushToken() -> String? {
        guard let data = load(key: pushTokenKey) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
