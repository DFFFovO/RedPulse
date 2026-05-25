//
//  Endpoint.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  API 端点协议定义。
//  声明 HTTP 请求的通用接口规范，包括路径、方法、请求头、
//  查询参数和请求体，并提供 URLRequest 构建的默认实现。
//

import Foundation

// MARK: - HTTPMethod

/// HTTP 请求方法枚举。
public enum HTTPMethod: String, Sendable {
    case GET
    case POST
    case PUT
    case PATCH
    case DELETE
}

// MARK: - Endpoint

/// API 端点协议，定义网络请求的标准接口。
///
/// 所有 API 端点均需遵循此协议，提供请求路径、HTTP 方法等基本信息。
/// 协议扩展中提供了 `headers`、`queryParameters`、`body` 的默认实现，
/// 以及 `asURLRequest(baseURL:)` 方法用于生成完整的 `URLRequest`。
///
/// - Note: 遵循 `Sendable` 协议，确保在并发环境中安全使用。
public protocol Endpoint: Sendable {
    nonisolated var path: String { get }
    nonisolated var method: HTTPMethod { get }
    nonisolated var headers: [String: String]? { get }
    nonisolated var queryParameters: [String: String]? { get }
    nonisolated var body: Data? { get }
}

public extension Endpoint {
    nonisolated var headers: [String: String]? {
        return ["Content-Type": "application/json"]
    }

    nonisolated var queryParameters: [String: String]? {
        return nil
    }

    nonisolated var body: Data? {
        return nil
    }

    nonisolated func asURLRequest(baseURL: URL) throws -> URLRequest {
        var components = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)
        if let queryParameters = queryParameters, !queryParameters.isEmpty {
            components?.queryItems = queryParameters.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = components?.url else {
            throw APIClientError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = method.rawValue
        request.allHTTPHeaderFields = headers
        request.httpBody = body
        request.timeoutInterval = 30
        return request
    }
}
