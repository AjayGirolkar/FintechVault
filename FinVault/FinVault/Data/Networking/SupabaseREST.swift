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
    private let functionsBaseURL: URL
    private let anonKey: String
    private let session: URLSession
    private let accessTokenProvider: (@Sendable () async throws -> String?)?
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    init(
        supabaseURL: URL,
        anonKey: String,
        accessTokenProvider: (@Sendable () async throws -> String?)? = nil,
        session: URLSession = .shared
    ) {
        self.baseURL = supabaseURL.appendingPathComponent("rest/v1")
        self.functionsBaseURL = supabaseURL.appendingPathComponent("functions/v1")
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

        // Mirror of the decoder for write bodies. Callers encode small per-call `Encodable`
        // structs (never domain entities) so they control snake_case columns, minor-unit money,
        // and bare-`date` strings. `timestamptz` columns are never written from the client
        // (DB `default now()` / triggers own them), so the date strategy rarely fires.
        let enc = JSONEncoder()
        enc.keyEncodingStrategy = .convertToSnakeCase
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc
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
        await applyAuthHeaders(to: &req)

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

    // MARK: - Writes

    /// POST /rest/v1/<table>. Pass `upsert: true` to add `resolution=merge-duplicates` so a primary-key
    /// collision updates the existing row instead of failing. Returns nothing (`Prefer: return=minimal`).
    /// `body` may be a single struct or an array (bulk insert).
    func insert<Body: Encodable & Sendable>(
        into table: String,
        _ body: Body,
        upsert: Bool = false
    ) async throws {
        let prefer = upsert ? "return=minimal,resolution=merge-duplicates" : "return=minimal"
        try await send(method: "POST", table: table, query: [], body: encode(body), prefer: prefer)
    }

    /// PATCH /rest/v1/<table> filtered by `match` (PostgREST filters, e.g. `("id", "eq.<uuid>")`).
    /// RLS scopes the update to the owner; always pass an explicit `id`/`user_id` filter so a missing
    /// filter never fans out across rows.
    func update<Body: Encodable & Sendable>(
        _ table: String,
        set body: Body,
        match query: [(String, String)]
    ) async throws {
        try await send(method: "PATCH", table: table, query: query, body: encode(body), prefer: "return=minimal")
    }

    /// DELETE /rest/v1/<table> filtered by `match`. A filter is mandatory — RLS scopes to the owner,
    /// but PostgREST would otherwise delete every visible row.
    func delete(from table: String, match query: [(String, String)]) async throws {
        try await send(method: "DELETE", table: table, query: query, body: nil, prefer: "return=minimal")
    }

    /// POST /functions/v1/<name> — invokes an Edge Function for server-mediated ops (transfers, etc.).
    /// Sends the user JWT + `apikey`, plus an optional `Idempotency-Key`. The response body is ignored;
    /// non-2xx maps to `NetworkError.httpError` carrying the function's JSON error for the caller to log.
    func invokeFunction<Body: Encodable & Sendable>(
        _ name: String,
        body: Body,
        idempotencyKey: String? = nil
    ) async throws {
        var req = URLRequest(url: functionsBaseURL.appendingPathComponent(name))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let idempotencyKey { req.setValue(idempotencyKey, forHTTPHeaderField: "Idempotency-Key") }
        await applyAuthHeaders(to: &req)
        req.httpBody = try encode(body)

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw NetworkError.networkError(URLError(.badServerResponse))
        }
        guard (200..<300).contains(http.statusCode) else {
            throw NetworkError.httpError(statusCode: http.statusCode, data: data)
        }
    }

    /// The current user's UUID, decoded from the access token's `sub` claim. PostgREST inserts must set
    /// `user_id` explicitly to satisfy the owner `WITH CHECK` RLS policy — the schema gives the column no
    /// `auth.uid()` default. Throws if there is no signed-in session.
    func currentUserID() async throws -> UUID {
        guard let provider = accessTokenProvider,
              let token = try? await provider(),
              !token.isEmpty else {
            throw NetworkError.invalidURL
        }
        let segments = token.split(separator: ".")
        guard segments.count == 3,
              let payload = Self.base64URLDecode(String(segments[1])),
              let json = try? JSONSerialization.jsonObject(with: payload) as? [String: Any],
              let sub = json["sub"] as? String,
              let uuid = UUID(uuidString: sub) else {
            throw NetworkError.invalidURL
        }
        return uuid
    }

    private func send(
        method: String,
        table: String,
        query: [(String, String)],
        body: Data?,
        prefer: String
    ) async throws {
        guard var comps = URLComponents(
            url: baseURL.appendingPathComponent(table),
            resolvingAgainstBaseURL: false
        ) else { throw NetworkError.invalidURL }
        if !query.isEmpty {
            comps.queryItems = query.map { URLQueryItem(name: $0.0, value: $0.1) }
        }
        guard let url = comps.url else { throw NetworkError.invalidURL }

        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(prefer, forHTTPHeaderField: "Prefer")
        await applyAuthHeaders(to: &req)
        req.httpBody = body

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw NetworkError.networkError(URLError(.badServerResponse))
        }
        guard (200..<300).contains(http.statusCode) else {
            throw NetworkError.httpError(statusCode: http.statusCode, data: data)
        }
    }

    private func encode<Body: Encodable>(_ body: Body) throws -> Data {
        do { return try encoder.encode(body) }
        catch { throw NetworkError.networkError(error) }
    }

    private func applyAuthHeaders(to req: inout URLRequest) async {
        req.setValue(anonKey, forHTTPHeaderField: "apikey")
        if let provider = accessTokenProvider,
           let token = try? await provider(),
           !token.isEmpty {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        } else {
            req.setValue("Bearer \(anonKey)", forHTTPHeaderField: "Authorization")
        }
    }

    private static func base64URLDecode(_ string: String) -> Data? {
        var s = string
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = s.count % 4
        if remainder > 0 { s += String(repeating: "=", count: 4 - remainder) }
        return Data(base64Encoded: s)
    }
}
