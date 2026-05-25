//
//  APIClient.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  网络请求客户端。
//  基于 Swift Actor 模型构建的线程安全 HTTP 客户端，
//  支持自动 Token 注入、401 自动刷新重试、JSON 解码，
//  以及 Debug/Release 环境的 BaseURL 自动切换。
//

import Foundation

// MARK: - APIClientError

/// API 客户端错误类型枚举。
///
/// 覆盖网络请求全生命周期中可能出现的错误场景：
/// 从 URL 构建失败到服务端返回异常状态码。
public enum APIClientError: Error {
    /// URL 构建失败（路径或查询参数无效）
    case invalidURL
    /// 请求执行失败（底层错误）
    case requestFailed(Error)
    /// JSON 解码失败
    case decodingFailed(Error)
    /// 认证过期（401），Token 刷新后仍然失败
    case unauthorized
    /// 服务端错误（4xx / 5xx）
    case serverError(statusCode: Int)
    /// 网络连接错误（无网络、超时等）
    case networkError(Error)
    /// 未知错误
    case unknown
}

// MARK: - TokenProvider

/// Token 提供者协议，由 `AuthService` 实现。
///
/// `APIClient` 通过此协议获取和刷新认证 Token，
/// 实现网络层与认证层的解耦。
public protocol TokenProvider: AnyObject, Sendable {
    nonisolated func getToken() -> String?
    func refreshToken() async throws -> String
}

public struct Config: Sendable {
    public var baseURL: URL

    public nonisolated init(baseURL: URL) {
        self.baseURL = baseURL
    }
}

public actor APIClient {
    public static let shared = APIClient()

    private var session: URLSession
    private var config: Config
    private weak var tokenProvider: TokenProvider?

    private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            let formats = [
                "yyyy-MM-dd'T'HH:mm:ss.SSSSSSZ",
                "yyyy-MM-dd'T'HH:mm:ss.SSSZ",
                "yyyy-MM-dd'T'HH:mm:ssZ",
                "yyyy-MM-dd'T'HH:mm:ss.SSSSSS",
                "yyyy-MM-dd'T'HH:mm:ss",
            ]
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            for format in formats {
                formatter.dateFormat = format
                if let date = formatter.date(from: string) { return date }
            }
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "无法解析日期: \(string)"
            )
        }
        return decoder
    }()

    private var refreshTask: Task<String, Error>?

    private init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 60
        // TODO: Implement SSL Certificate Pinning via URLSessionDelegate
        session = URLSession(configuration: configuration)
        #if DEBUG
        config = Config(baseURL: URL(string: "http://localhost:8000")!)
        #else
        config = Config(baseURL: URL(string: "http://114.55.97.114")!)
        #endif
    }

    public func configure(with config: Config, tokenProvider: TokenProvider) {
        self.config = config
        self.tokenProvider = tokenProvider
    }

    public func configure(session: URLSession) {
        self.session = session
    }

    public func request<T: Decodable>(_ endpoint: Endpoint, type: T.Type) async throws -> T {
        let request = try await buildSecuredRequest(endpoint)
        return try await executeRequest(request, endpoint: endpoint)
    }

    public func request<T: Decodable>(_ endpoint: Endpoint, type: T.Type, body: some Encodable) async throws -> T {
        let encodedBody = try JSONEncoder().encode(body)
        let bodyEndpoint = BodyEndpoint(wrapping: endpoint, data: encodedBody)
        let request = try await buildSecuredRequest(bodyEndpoint)
        return try await executeRequest(request, endpoint: bodyEndpoint)
    }

    private func buildSecuredRequest(_ endpoint: Endpoint) async throws -> URLRequest {
        var request = try endpoint.asURLRequest(baseURL: config.baseURL)
        if let token = tokenProvider?.getToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    private func executeRequest<T: Decodable>(_ request: URLRequest, endpoint: Endpoint) async throws -> T {
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIClientError.networkError(error)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIClientError.unknown
        }

        switch httpResponse.statusCode {
        case 200...299:
            do {
                return try decoder.decode(T.self, from: data)
            } catch {
                throw APIClientError.decodingFailed(error)
            }
        case 401:
            return try await handleRetryWithRefresh(endpoint: endpoint)
        case 400...499:
            throw APIClientError.serverError(statusCode: httpResponse.statusCode)
        case 500...599:
            throw APIClientError.serverError(statusCode: httpResponse.statusCode)
        default:
            throw APIClientError.unknown
        }
    }

    private func handleRetryWithRefresh<T: Decodable>(endpoint: Endpoint) async throws -> T {
        let newToken = try await refreshTokenIfNeeded()
        var retryRequest = try endpoint.asURLRequest(baseURL: config.baseURL)
        retryRequest.setValue("Bearer \(newToken)", forHTTPHeaderField: "Authorization")

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(for: retryRequest)
        } catch {
            throw APIClientError.networkError(error)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIClientError.unknown
        }

        switch httpResponse.statusCode {
        case 200...299:
            do {
                return try decoder.decode(T.self, from: data)
            } catch {
                throw APIClientError.decodingFailed(error)
            }
        case 401:
            throw APIClientError.unauthorized
        case 400...499:
            throw APIClientError.serverError(statusCode: httpResponse.statusCode)
        case 500...599:
            throw APIClientError.serverError(statusCode: httpResponse.statusCode)
        default:
            throw APIClientError.unknown
        }
    }

    private func refreshTokenIfNeeded() async throws -> String {
        if let task = refreshTask {
            return try await task.value
        }
        guard let provider = tokenProvider else {
            throw APIClientError.unauthorized
        }
        let task = Task { [weak provider] in
            guard let provider = provider else {
                throw APIClientError.unauthorized
            }
            return try await provider.refreshToken()
        }
        refreshTask = task
        defer { refreshTask = nil }
        return try await task.value
    }
}

private struct BodyEndpoint: Endpoint {
    nonisolated let path: String
    nonisolated let method: HTTPMethod
    nonisolated let headers: [String: String]?
    nonisolated let queryParameters: [String: String]?
    nonisolated let body: Data?

    nonisolated init(wrapping endpoint: Endpoint, data: Data) {
        self.path = endpoint.path
        self.method = endpoint.method
        var mergedHeaders = endpoint.headers ?? [:]
        mergedHeaders["Content-Type"] = "application/json"
        self.headers = mergedHeaders
        self.queryParameters = endpoint.queryParameters
        self.body = data
    }
}
