//
//  KeychainManager.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  Keychain 安全存储管理器。
//  封装 iOS Security 框架的 Keychain Services API，
//  提供 Access Token、Refresh Token、用户信息、应用锁状态和推送 Token 的安全读写。
//

import Foundation
import Security

// MARK: - KeychainManager

/// Keychain 安全存储管理器，所有敏感数据的统一存取入口。
///
/// 使用 `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` 保护等级，
/// 确保数据仅在设备解锁时可访问，且不会备份到 iCloud。
///
/// 提供以下存储域：
/// - **Access Token / Refresh Token**：JWT 认证令牌
/// - **UserInfo**：用户基本信息（JSON 编码）
/// - **App Lock**：应用锁启用状态（布尔值）
/// - **Push Token**：APNs 设备推送令牌
public enum KeychainManager {

    private nonisolated static let service = "com.redpulse.keychain"
    private nonisolated static let accessTokenKey = "com.redpulse.accessToken"
    private nonisolated static let refreshTokenKey = "com.redpulse.refreshToken"

    public nonisolated static func save(key: String, data: Data) -> Bool {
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

    public nonisolated static func load(key: String) -> Data? {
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

    public nonisolated static func delete(key: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess
    }

    public nonisolated static func clear() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service
        ]
        SecItemDelete(query as CFDictionary)
    }

    public nonisolated static func saveAccessToken(_ token: String) -> Bool {
        guard let data = token.data(using: .utf8) else { return false }
        return save(key: accessTokenKey, data: data)
    }

    public nonisolated static func saveRefreshToken(_ token: String) -> Bool {
        guard let data = token.data(using: .utf8) else { return false }
        return save(key: refreshTokenKey, data: data)
    }

    public nonisolated static func loadAccessToken() -> String? {
        guard let data = load(key: accessTokenKey) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public nonisolated static func loadRefreshToken() -> String? {
        guard let data = load(key: refreshTokenKey) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public nonisolated static func deleteAccessToken() -> Bool {
        return delete(key: accessTokenKey)
    }

    public nonisolated static func deleteRefreshToken() -> Bool {
        return delete(key: refreshTokenKey)
    }

    private nonisolated static let userInfoKey = "com.redpulse.userInfo"

    public nonisolated static func saveUserInfo(_ userInfo: UserInfo) -> Bool {
        guard let data = try? JSONEncoder().encode(userInfo) else { return false }
        return save(key: userInfoKey, data: data)
    }

    public nonisolated static func loadUserInfo() -> UserInfo? {
        guard let data = load(key: userInfoKey) else { return nil }
        return try? JSONDecoder().decode(UserInfo.self, from: data)
    }

    public nonisolated static func deleteUserInfo() -> Bool {
        return delete(key: userInfoKey)
    }

    private nonisolated static let appLockKey = "com.redpulse.appLock"

    public nonisolated static func saveAppLockEnabled(_ enabled: Bool) -> Bool {
        let data = Data([enabled ? 1 : 0])
        return save(key: appLockKey, data: data)
    }

    public nonisolated static func loadAppLockEnabled() -> Bool {
        guard let data = load(key: appLockKey) else { return false }
        return data.first == 1
    }

    public nonisolated static func deleteAppLock() -> Bool {
        return delete(key: appLockKey)
    }

    private nonisolated static let pushTokenKey = "com.redpulse.pushToken"

    public nonisolated static func savePushToken(_ token: String) {
        guard let data = token.data(using: .utf8) else { return }
        _ = save(key: pushTokenKey, data: data)
    }

    public nonisolated static func loadPushToken() -> String? {
        guard let data = load(key: pushTokenKey) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
