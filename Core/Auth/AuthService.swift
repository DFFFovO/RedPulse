//
//  AuthService.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  核心认证服务。
//  管理用户的完整认证生命周期，包括登录、Token 刷新、
//  用户信息持久化、登出和账号注销，并实现 TokenProvider 协议供 APIClient 使用。
//

import Foundation
import Combine

// MARK: - UserInfo

/// 用户基本信息模型，支持 Keychain 持久化。
///
/// 存储用户的唯一标识、手机号、昵称和头像 URL，
/// 通过 `KeychainManager` 进行安全存储和读取。
public struct UserInfo: Equatable, Sendable {
    public let id: String
    public let phone: String
    public let nickname: String?
    public let avatarURL: String?

    public nonisolated init(id: String, phone: String, nickname: String?, avatarURL: String?) {
        self.id = id
        self.phone = phone
        self.nickname = nickname
        self.avatarURL = avatarURL
    }
}

extension UserInfo: Codable {
    private enum CodingKeys: String, CodingKey {
        case id, phone, nickname, avatarURL
    }

    public nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try c.decode(String.self, forKey: .id),
            phone: try c.decode(String.self, forKey: .phone),
            nickname: try c.decodeIfPresent(String.self, forKey: .nickname),
            avatarURL: try c.decodeIfPresent(String.self, forKey: .avatarURL)
        )
    }

    public nonisolated func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(phone, forKey: .phone)
        try c.encodeIfPresent(nickname, forKey: .nickname)
        try c.encodeIfPresent(avatarURL, forKey: .avatarURL)
    }
}

public enum AuthError: Error, LocalizedError {
    case invalidPhone
    case invalidCode
    case networkError(Error)
    case serverError(String)
    case unauthorized
    case unknown

    public var errorDescription: String? {
        switch self {
        case .invalidPhone:
            return "请输入有效的手机号码"
        case .invalidCode:
            return "请输入有效的验证码"
        case .networkError(let error):
            return "网络错误：\(error.localizedDescription)"
        case .serverError(let message):
            return message
        case .unauthorized:
            return "登录已过期，请重新登录"
        case .unknown:
            return "未知错误，请稍后重试"
        }
    }
}

@MainActor
public final class AuthService: ObservableObject, TokenProvider {

    public static let shared = AuthService()

    @Published public var isAuthenticated: Bool = false
    @Published public var user: UserInfo?

    private init() {
        if KeychainManager.loadAccessToken() != nil {
            isAuthenticated = true
            user = KeychainManager.loadUserInfo()
        } else {
            #if DEBUG
            enterTestMode()
            #endif
        }
    }

    #if DEBUG
    public func enterTestMode() {
        let mock = UserInfo(
            id: "test-user-001",
            phone: "13800000000",
            nickname: "测试用户",
            avatarURL: nil
        )
        user = mock
        isAuthenticated = true
    }
    #endif

    public func sendVerificationCode(phone: String) async throws {
        guard phone.count == 11, phone.allSatisfy(\.isNumber) else {
            throw AuthError.invalidPhone
        }
        #if DEBUG
        return
        #else
        struct SendCodeRequest: Codable { let phone: String }
        struct SendCodeResponse: Codable { let message: String }
        do {
            let _: SendCodeResponse = try await APIClient.shared.request(
                AuthEndpoint.sendCode,
                type: SendCodeResponse.self,
                body: SendCodeRequest(phone: phone)
            )
        } catch let error as APIClientError {
            switch error {
            case .serverError(let code):
                throw AuthError.serverError("发送失败 (\(code))")
            case .networkError(let e):
                throw AuthError.networkError(e)
            default:
                throw AuthError.unknown
            }
        }
        #endif
    }

    public func login(phone: String, code: String) async throws {
        guard phone.count == 11, phone.allSatisfy(\.isNumber) else {
            throw AuthError.invalidPhone
        }
        guard code.count == 6, code.allSatisfy(\.isNumber) else {
            throw AuthError.invalidCode
        }

        #if DEBUG
        guard code == "000000" else {
            throw AuthError.serverError("验证码错误")
        }
        let mock = UserInfo(
            id: "test-user-001",
            phone: phone,
            nickname: "小李运营",
            avatarURL: nil
        )
        user = mock
        isAuthenticated = true
        return
        #else
        let request = LoginRequest(phone: phone, code: code)
        let endpoint = AuthEndpoint.login

        do {
            let response: LoginResponse = try await APIClient.shared.request(endpoint, type: LoginResponse.self, body: request)

            let saved = KeychainManager.saveAccessToken(response.token)
            if !saved {
                throw AuthError.unknown
            }

            let userInfo = UserInfo(
                id: response.user.id,
                phone: response.user.phone,
                nickname: response.user.nickname,
                avatarURL: response.user.avatar
            )
            _ = KeychainManager.saveUserInfo(userInfo)
            user = userInfo
            isAuthenticated = true
        } catch let error as AuthError {
            throw error
        } catch let error as APIClientError {
            switch error {
            case .unauthorized:
                throw AuthError.unauthorized
            case .serverError(let code):
                throw AuthError.serverError("服务器错误 (\(code))")
            case .networkError(let underlying):
                throw AuthError.networkError(underlying)
            case .decodingFailed:
                throw AuthError.unknown
            case .invalidURL:
                throw AuthError.unknown
            case .requestFailed(let underlying):
                throw AuthError.networkError(underlying)
            case .unknown:
                throw AuthError.unknown
            }
        } catch {
            throw AuthError.networkError(error)
        }
        #endif
    }

    public func register(phone: String, code: String) async throws {
        guard phone.count == 11, phone.allSatisfy(\.isNumber) else {
            throw AuthError.invalidPhone
        }
        guard code.count == 6, code.allSatisfy(\.isNumber) else {
            throw AuthError.invalidCode
        }

        #if DEBUG
        guard code == "000000" else {
            throw AuthError.serverError("验证码错误")
        }
        let mock = UserInfo(
            id: "test-user-001",
            phone: phone,
            nickname: "小李运营",
            avatarURL: nil
        )
        user = mock
        isAuthenticated = true
        return
        #else
        let request = LoginRequest(phone: phone, code: code)
        let endpoint = AuthEndpoint.register

        do {
            let response: LoginResponse = try await APIClient.shared.request(endpoint, type: LoginResponse.self, body: request)

            let saved = KeychainManager.saveAccessToken(response.token)
            if !saved {
                throw AuthError.unknown
            }

            let userInfo = UserInfo(
                id: response.user.id,
                phone: response.user.phone,
                nickname: response.user.nickname,
                avatarURL: response.user.avatar
            )
            _ = KeychainManager.saveUserInfo(userInfo)
            user = userInfo
            isAuthenticated = true
        } catch let error as AuthError {
            throw error
        } catch let error as APIClientError {
            switch error {
            case .unauthorized:
                throw AuthError.unauthorized
            case .serverError(let code):
                throw AuthError.serverError("服务器错误 (\(code))")
            case .networkError(let underlying):
                throw AuthError.networkError(underlying)
            case .decodingFailed:
                throw AuthError.unknown
            case .invalidURL:
                throw AuthError.unknown
            case .requestFailed(let underlying):
                throw AuthError.networkError(underlying)
            case .unknown:
                throw AuthError.unknown
            }
        } catch {
            throw AuthError.networkError(error)
        }
        #endif
    }

    public func logout() {
        _ = KeychainManager.deleteAccessToken()
        _ = KeychainManager.deleteRefreshToken()
        _ = KeychainManager.deleteUserInfo()
        user = nil
        isAuthenticated = false
    }

    public func refreshToken() async throws -> String {
        guard let currentRefreshToken = KeychainManager.loadRefreshToken() else {
            throw AuthError.unauthorized
        }

        let request = RefreshTokenRequest(token: currentRefreshToken)
        let endpoint = AuthEndpoint.refresh

        do {
            let response: RefreshTokenResponse = try await APIClient.shared.request(endpoint, type: RefreshTokenResponse.self, body: request)
            let saved = KeychainManager.saveAccessToken(response.token)
            if !saved {
                throw AuthError.unknown
            }
            return response.token
        } catch let error as AuthError {
            throw error
        } catch let error as APIClientError {
            switch error {
            case .unauthorized:
                logout()
                throw AuthError.unauthorized
            case .serverError(let code):
                throw AuthError.serverError("服务器错误 (\(code))")
            case .networkError(let underlying):
                throw AuthError.networkError(underlying)
            default:
                throw AuthError.unknown
            }
        } catch {
            throw AuthError.networkError(error)
        }
    }

    public func deleteAccount(verificationCode: String) async throws {
        guard verificationCode.count == 6, verificationCode.allSatisfy(\.isNumber) else {
            throw AuthError.invalidCode
        }

        let body = ["code": verificationCode]
        let endpoint = AuthEndpoint.deleteAccount

        do {
            let _: EmptyResponse = try await APIClient.shared.request(endpoint, type: EmptyResponse.self, body: body)
            _ = KeychainManager.deleteAccessToken()
            _ = KeychainManager.deleteRefreshToken()
            user = nil
            isAuthenticated = false
        } catch let error as AuthError {
            throw error
        } catch let error as APIClientError {
            switch error {
            case .unauthorized:
                throw AuthError.unauthorized
            case .serverError(let code):
                throw AuthError.serverError("服务器错误 (\(code))")
            case .networkError(let underlying):
                throw AuthError.networkError(underlying)
            default:
                throw AuthError.unknown
            }
        } catch {
            throw AuthError.networkError(error)
        }
    }

    public nonisolated func getToken() -> String? {
        return KeychainManager.loadAccessToken()
    }
}

private enum AuthEndpoint: Endpoint {
    case sendCode
    case login
    case register
    case refresh
    case deleteAccount

    nonisolated var path: String {
        switch self {
        case .sendCode:
            return "/v1/auth/send-code"
        case .login:
            return "/v1/auth/login"
        case .register:
            return "/v1/auth/login"
        case .refresh:
            return "/v1/auth/refresh"
        case .deleteAccount:
            return "/v1/auth/logout"
        }
    }

    nonisolated var method: HTTPMethod {
        switch self {
        case .sendCode, .login, .register, .refresh, .deleteAccount:
            return .POST
        }
    }
}

private struct EmptyResponse: Codable {}
