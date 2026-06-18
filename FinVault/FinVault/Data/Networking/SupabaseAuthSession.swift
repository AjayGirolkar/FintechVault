import Foundation
import OSLog
import AuthKit
import SecurityKit
import NetworkingKit

/// App-side Supabase GoTrue session — the single source of truth for the access-token JWT that
/// `SupabaseREST` (and `SupabaseAIProvider`) attach as `Authorization: Bearer`.
///
/// Why this exists instead of iOSKit's `SupabaseTokenProvider`: that provider is backed by the
/// supabase-swift `SupabaseClient`, and its `store(accessToken:refreshToken:)` only persists the
/// *refresh* token to Keychain — it never surfaces the access token, so `currentAccessToken()`
/// returns nil until the SDK client itself performs a sign-in. The app can't drive that client
/// (supabase-swift is a *transitive* dep of the pinned iOSKit package — not importable here), so
/// email/password login was going through `MockSignInUseCase` and no JWT ever reached PostgREST →
/// every RLS-scoped read came back empty and Profile errored. This actor signs in directly against
/// the GoTrue REST endpoint, keeps the access token in memory, refreshes it when it expires, and
/// persists the refresh token to Keychain for silent restore on next launch.
///
/// Lives in the app target next to `SupabaseREST`/`SupabaseAIProvider` for the same reason they do.
actor SupabaseAuthSession: TokenProviding {
    private let tokenURL: URL
    private let signupURL: URL
    private let recoverURL: URL
    private let anonKey: String
    private let keychain: any KeychainServicing
    private let session: URLSession

    private static let refreshTokenKey = "supabase.refresh_token"
    /// Refresh slightly before the real expiry so an in-flight request never races the cutoff.
    private static let expiryGuard: TimeInterval = 60

    private var accessToken: String?
    private var expiresAt: Date?
    private var refreshToken: String?

    init(
        supabaseURL: URL,
        anonKey: String,
        keychain: any KeychainServicing,
        session: URLSession = .shared
    ) {
        self.tokenURL = supabaseURL.appendingPathComponent("auth/v1/token")
        self.signupURL = supabaseURL.appendingPathComponent("auth/v1/signup")
        self.recoverURL = supabaseURL.appendingPathComponent("auth/v1/recover")
        self.anonKey = anonKey
        self.keychain = keychain
        self.session = session
    }

    // MARK: - Sign in

    /// Email/password sign-in via `POST /auth/v1/token?grant_type=password`. Populates the in-memory
    /// session and persists the refresh token, then returns the domain `(AuthUser, AuthTokens)` the
    /// login view model expects.
    func signIn(email: String, password: String) async throws -> (AuthUser, AuthTokens) {
        let resp = try await requestToken(
            grantType: "password",
            body: ["email": email, "password": password]
        )
        apply(resp)
        return (resp.authUser, AuthTokens(accessToken: resp.accessToken, refreshToken: resp.refreshToken))
    }

    /// Native social sign-in via `POST /auth/v1/token?grant_type=id_token`. Exchanges a provider ID
    /// token (e.g. Google's, from `GIDSignIn`) for a Supabase session — auto-creating the `auth.users`
    /// row on first sign-in — and keeps the JWT in this same actor so `SupabaseREST` is live at once.
    /// `nonce` is omitted for the iOS GoogleSignIn flow (Supabase "Skip nonce checks" must be ON).
    func signInWithIDToken(provider: String, idToken: String, nonce: String? = nil) async throws -> (AuthUser, AuthTokens) {
        var body = ["provider": provider, "id_token": idToken]
        if let nonce { body["nonce"] = nonce }
        let resp = try await requestToken(grantType: "id_token", body: body)
        apply(resp)
        return (resp.authUser, AuthTokens(accessToken: resp.accessToken, refreshToken: resp.refreshToken))
    }

    // MARK: - Sign up / reset

    /// Email/password registration via `POST /auth/v1/signup`. `full_name` rides in `data` →
    /// `user_metadata.full_name` (the same key `TokenResponse.GoTrueUser` reads back).
    ///
    /// Two server behaviours, both handled:
    /// - **Auto-confirm ON** (dashboard: Email → "Confirm email" OFF) → GoTrue returns a full session;
    ///   we apply it and return real tokens, so the user lands logged in immediately.
    /// - **Confirm-email ON** (default) → GoTrue returns the created user but **no session**; there are
    ///   no tokens to return, so we throw ``SupabaseAuthFlowError/emailConfirmationRequired`` whose
    ///   message tells the user to confirm via email and then log in.
    func signUp(name: String, email: String, password: String) async throws -> (AuthUser, AuthTokens) {
        let body: [String: Any] = [
            "email": email,
            "password": password,
            "data": ["full_name": name]
        ]
        let (data, http) = try await send(to: signupURL, body: body)
        guard (200..<300).contains(http.statusCode) else {
            let msg = String(data: data, encoding: .utf8) ?? "<non-utf8>"
            Logger.app.error("GoTrue signup failed [\(http.statusCode)]: \(msg, privacy: .public)")
            throw NetworkError.httpError(statusCode: http.statusCode, data: data)
        }
        if let resp = try? Self.decoder.decode(TokenResponse.self, from: data), !resp.accessToken.isEmpty {
            apply(resp)
            return (resp.authUser, AuthTokens(accessToken: resp.accessToken, refreshToken: resp.refreshToken))
        }
        throw SupabaseAuthFlowError.emailConfirmationRequired
    }

    /// Sends a password-recovery email via `POST /auth/v1/recover` (200 + empty body on success). The
    /// emailed link redirects to `finvault://auth-callback` (type=recovery); completing the in-app
    /// "set new password" step from that deep link is a follow-up — this only triggers the email.
    func resetPassword(email: String) async throws {
        let (data, http) = try await send(to: recoverURL, body: ["email": email])
        guard (200..<300).contains(http.statusCode) else {
            let msg = String(data: data, encoding: .utf8) ?? "<non-utf8>"
            Logger.app.error("GoTrue recover failed [\(http.statusCode)]: \(msg, privacy: .public)")
            throw NetworkError.httpError(statusCode: http.statusCode, data: data)
        }
    }

    // MARK: - TokenProviding

    func store(accessToken: String, refreshToken: String) async throws {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresAt = Self.expiry(fromJWT: accessToken)
        persistRefreshToken(refreshToken)
    }

    func clearTokens() async throws {
        accessToken = nil
        expiresAt = nil
        refreshToken = nil
        try? keychain.remove(Self.refreshTokenKey)
    }

    /// Returns a non-expired access token, transparently refreshing via the stored refresh token when
    /// the current one is missing/stale. Returns nil only when there is no recoverable session, in
    /// which case `SupabaseREST` falls back to the anon key (public-only reads).
    func currentAccessToken() async throws -> String? {
        if let token = accessToken,
           let expiresAt,
           expiresAt.timeIntervalSinceNow > Self.expiryGuard {
            return token
        }
        guard let refresh = refreshToken ?? loadStoredRefreshToken() else { return nil }
        do {
            let resp = try await requestToken(grantType: "refresh_token", body: ["refresh_token": refresh])
            apply(resp)
            return resp.accessToken
        } catch {
            // Refresh token revoked/expired — drop it so we stop retrying a dead session.
            try? await clearTokens()
            return nil
        }
    }

    /// Called once at launch (`FinVaultApp`). Rehydrates a session from the persisted refresh token so a
    /// returning user lands logged in without re-entering credentials.
    func startObservingAuthChanges() async {
        guard accessToken == nil, let refresh = loadStoredRefreshToken() else { return }
        refreshToken = refresh
        _ = try? await currentAccessToken()
    }

    func stopObservingAuthChanges() async {}

    // MARK: - Internals

    private func apply(_ resp: TokenResponse) {
        accessToken = resp.accessToken
        refreshToken = resp.refreshToken
        expiresAt = Date().addingTimeInterval(TimeInterval(resp.expiresIn))
        persistRefreshToken(resp.refreshToken)
    }

    /// Persisted without a biometric ACL (`.whenPasscodeSetThisDeviceOnly`) so launch-time restore is
    /// silent — the refresh token alone is low-value (server-revocable, RLS-scoped), and the sensitive
    /// per-screen biometric gate already lives in the app's unlock flow.
    private func persistRefreshToken(_ token: String) {
        guard let data = token.data(using: .utf8) else { return }
        try? keychain.set(data, for: Self.refreshTokenKey, protection: .whenPasscodeSetThisDeviceOnly)
    }

    private func loadStoredRefreshToken() -> String? {
        guard let data = try? keychain.get(Self.refreshTokenKey, prompt: nil) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func requestToken(grantType: String, body: [String: String]) async throws -> TokenResponse {
        guard var comps = URLComponents(url: tokenURL, resolvingAgainstBaseURL: false) else {
            throw NetworkError.invalidURL
        }
        comps.queryItems = [URLQueryItem(name: "grant_type", value: grantType)]
        guard let url = comps.url else { throw NetworkError.invalidURL }

        let (data, http) = try await send(to: url, body: body)
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? "<non-utf8>"
            Logger.app.error("GoTrue \(grantType) failed [\(http.statusCode)]: \(body, privacy: .public)")
            throw NetworkError.httpError(statusCode: http.statusCode, data: data)
        }
        do {
            return try Self.decoder.decode(TokenResponse.self, from: data)
        } catch {
            throw NetworkError.decodingError(error)
        }
    }

    /// Shared GoTrue POST: JSON body + `apikey` header, returns the raw `(Data, HTTPURLResponse)` so each
    /// caller maps status/decoding itself (the token path decodes a session; signup/recover branch on it).
    private func send(to url: URL, body: [String: Any]) async throws -> (Data, HTTPURLResponse) {
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue(anonKey, forHTTPHeaderField: "apikey")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw NetworkError.networkError(URLError(.badServerResponse))
        }
        return (data, http)
    }

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    /// Decodes the `exp` claim from a JWT so `store(...)` (which receives no `expires_in`) can still
    /// schedule a refresh. Falls back to a short window if the token is unparseable.
    private static func expiry(fromJWT jwt: String) -> Date? {
        let parts = jwt.split(separator: ".")
        guard parts.count == 3,
              let payload = base64URLDecode(String(parts[1])),
              let json = try? JSONSerialization.jsonObject(with: payload) as? [String: Any],
              let exp = json["exp"] as? Double else {
            return Date().addingTimeInterval(3600)
        }
        return Date(timeIntervalSince1970: exp)
    }

    private static func base64URLDecode(_ string: String) -> Data? {
        var s = string
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = s.count % 4
        if remainder > 0 { s += String(repeating: "=", count: 4 - remainder) }
        return Data(base64Encoded: s)
    }

    // MARK: - DTO

    private struct TokenResponse: Decodable {
        let accessToken: String
        let refreshToken: String
        let expiresIn: Int
        let user: GoTrueUser

        struct GoTrueUser: Decodable {
            let id: UUID
            let email: String?
            let userMetadata: Metadata?

            struct Metadata: Decodable {
                let fullName: String?
            }
        }

        var authUser: AuthUser {
            let fallbackName = user.email?.split(separator: "@").first.map(String.init) ?? "User"
            return AuthUser(
                id: user.id,
                name: user.userMetadata?.fullName ?? fallbackName,
                email: user.email ?? ""
            )
        }
    }
}

/// Live email/password `SignInUseCasing` backed by ``SupabaseAuthSession`` — replaces `MockSignInUseCase`
/// whenever Supabase keys are configured. The login view model's subsequent
/// `tokenProvider.store(...)` call lands on the same session actor, so the JWT is already live.
struct SupabaseEmailPasswordSignIn: SignInUseCasing {
    let session: SupabaseAuthSession

    func execute(email: String, password: String) async throws -> (AuthUser, AuthTokens) {
        try await session.signIn(email: email, password: password)
    }
}

/// Live `SignUpUseCasing` backed by ``SupabaseAuthSession`` — replaces `MockSignUpUseCase` when Supabase
/// keys are configured.
struct SupabaseEmailPasswordSignUp: SignUpUseCasing {
    let session: SupabaseAuthSession

    func execute(name: String, email: String, password: String) async throws -> (AuthUser, AuthTokens) {
        try await session.signUp(name: name, email: email, password: password)
    }
}

/// Live `ResetPasswordUseCasing` backed by ``SupabaseAuthSession`` — replaces `MockResetPasswordUseCase`
/// when Supabase keys are configured.
struct SupabasePasswordReset: ResetPasswordUseCasing {
    let session: SupabaseAuthSession

    func execute(email: String) async throws {
        try await session.resetPassword(email: email)
    }
}

/// Surfaced when registration succeeds server-side but GoTrue returns no session because email
/// confirmation is required. The `SignupViewModel` shows `errorDescription` as its banner.
enum SupabaseAuthFlowError: LocalizedError {
    case emailConfirmationRequired

    var errorDescription: String? {
        switch self {
        case .emailConfirmationRequired:
            return "Account created. Check your email to confirm your address, then log in."
        }
    }
}
