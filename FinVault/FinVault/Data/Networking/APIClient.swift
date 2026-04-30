import Foundation
import OSLog

actor APIClient {
    enum Mode: Sendable {
        case mock
        case live(baseURL: URL)
    }

    let mode: Mode
    private let session: URLSession
    private let retryPolicy: RetryPolicy
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    init(mode: Mode, pinnedHashes: Set<Data> = [], retryPolicy: RetryPolicy = .default) {
        self.mode = mode
        self.retryPolicy = retryPolicy

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        switch mode {
        case .mock:
            self.session = .shared
        case .live:
            let validator = CertificatePinningValidator(pinnedSPKIHashes: pinnedHashes)
            let delegate = PinnedURLSessionDelegate(validator: validator)
            self.session = URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)
        }
    }

    func request<T: Decodable & Sendable>(_ endpoint: some Endpoint) async throws -> T {
        switch mode {
        case .mock:
            try await Task.sleep(for: .milliseconds(300))
            return try JSONMockLoader.load(endpoint.mockJSONFile, decoder: decoder)
        case .live(let baseURL):
            return try await liveRequest(endpoint, baseURL: baseURL)
        }
    }

    func requestVoid(_ endpoint: some Endpoint) async throws {
        switch mode {
        case .mock:
            try await Task.sleep(for: .milliseconds(300))
        case .live(let baseURL):
            let _: EmptyResponse = try await liveRequest(endpoint, baseURL: baseURL)
        }
    }

    // MARK: - Private

    private func liveRequest<T: Decodable & Sendable>(
        _ endpoint: some Endpoint,
        baseURL: URL
    ) async throws -> T {
        guard var components = URLComponents(
            url: baseURL.appendingPathComponent(endpoint.path),
            resolvingAgainstBaseURL: false
        ) else { throw APIError.invalidURL }

        if !endpoint.queryItems.isEmpty {
            components.queryItems = endpoint.queryItems
        }
        guard let url = components.url else { throw APIError.invalidURL }

        var req = URLRequest(url: url)
        req.httpMethod = endpoint.method.rawValue
        req.httpBody = endpoint.body
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")

        var lastError: Error = APIError.invalidURL
        for attempt in 1...retryPolicy.maxAttempts {
            do {
                let (data, response) = try await session.data(for: req)
                guard let http = response as? HTTPURLResponse else {
                    throw APIError.networkError(URLError(.badServerResponse))
                }
                guard (200..<300).contains(http.statusCode) else {
                    throw APIError.httpError(statusCode: http.statusCode, data: data)
                }
                do {
                    return try decoder.decode(T.self, from: data)
                } catch {
                    throw APIError.decodingError(error)
                }
            } catch let error as APIError {
                switch error {
                case .httpError(let code, _) where code < 500:
                    throw error
                case .decodingError:
                    throw error
                default:
                    lastError = error
                }
            } catch {
                lastError = APIError.networkError(error)
            }
            if attempt < retryPolicy.maxAttempts {
                let delay = retryPolicy.delay(for: attempt)
                try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            }
        }
        throw lastError
    }
}

private struct EmptyResponse: Codable {}
