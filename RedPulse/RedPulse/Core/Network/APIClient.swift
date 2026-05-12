import Foundation

public enum APIClientError: Error {
    case invalidURL
    case requestFailed(Error)
    case decodingFailed(Error)
    case unauthorized
    case serverError(statusCode: Int)
    case networkError(Error)
    case unknown
}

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
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSZ"
        decoder.dateDecodingStrategy = .formatted(formatter)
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
        config = Config(baseURL: URL(string: "http://localhost:8080")!)
        #else
        config = Config(baseURL: URL(string: "https://api.redpulse.app")!)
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
