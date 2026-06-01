import Foundation

/// Minimal PostgREST client for Supabase tables.
///
/// Use one instance per app (constructed in `AppContainer`). Each call hits
/// `<supabaseURL>/rest/v1/<table>` with `apikey` + optional `Authorization`.
///
/// Decoder uses `convertFromSnakeCase` so DB columns like `requires_consumer_number`
/// map onto Swift `requiresConsumerNumber` automatically. Enums whose Swift raw
/// values diverge from DB enum labels (e.g. `creditCard` ↔ `credit_card`) need
/// per-DTO handling — write a `*DTO` type for those tables, do not touch domain.
actor SupabaseREST {
    private let baseURL: URL
    private let anonKey: String
    private let session: URLSession
    private let accessTokenProvider: (@Sendable () async throws -> String?)?
    private let decoder: JSONDecoder

    init(
        supabaseURL: URL,
        anonKey: String,
        accessTokenProvider: (@Sendable () async throws -> String?)? = nil,
        session: URLSession = .shared
    ) {
        self.baseURL = supabaseURL.appendingPathComponent("rest/v1")
        self.anonKey = anonKey
        self.accessTokenProvider = accessTokenProvider
        self.session = session

        let dec = JSONDecoder()
        dec.keyDecodingStrategy = .convertFromSnakeCase
        dec.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let raw = try container.decode(String.self)
            if let date = Self.iso8601(raw) { return date }
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unrecognised ISO8601 timestamp: \(raw)"
            )
        }
        self.decoder = dec
    }

    /// PostgREST serialises `timestamptz` with fractional seconds (microseconds), which the
    /// stock `.iso8601` strategy rejects. Try fractional first, fall back to plain. Bare `date`
    /// columns are decoded as `String` by callers (`DateOnly`), so they never reach this path.
    private static func iso8601(_ string: String) -> Date? {
        if let date = fractionalFormatter.date(from: string) { return date }
        return plainFormatter.date(from: string)
    }

    private static let fractionalFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let plainFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    /// GET /rest/v1/<table> with optional PostgREST query (e.g. `["select": "*", "is_active": "eq.true"]`).
    func select<T: Decodable & Sendable>(
        _: T.Type = T.self,
        from table: String,
        query: [(String, String)] = [("select", "*")]
    ) async throws -> [T] {
        guard var comps = URLComponents(
            url: baseURL.appendingPathComponent(table),
            resolvingAgainstBaseURL: false
        ) else { throw NetworkError.invalidURL }
        comps.queryItems = query.map { URLQueryItem(name: $0.0, value: $0.1) }
        guard let url = comps.url else { throw NetworkError.invalidURL }

        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue(anonKey, forHTTPHeaderField: "apikey")
        if let provider = accessTokenProvider,
           let token = try? await provider(),
           !token.isEmpty {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        } else {
            req.setValue("Bearer \(anonKey)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw NetworkError.networkError(URLError(.badServerResponse))
        }
        guard (200..<300).contains(http.statusCode) else {
            throw NetworkError.httpError(statusCode: http.statusCode, data: data)
        }
        do {
            return try decoder.decode([T].self, from: data)
        } catch {
            throw NetworkError.decodingError(error)
        }
    }
}
