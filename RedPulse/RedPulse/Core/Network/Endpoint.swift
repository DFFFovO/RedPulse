import Foundation

public enum HTTPMethod: String, Sendable {
    case GET
    case POST
    case PUT
    case DELETE
}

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
