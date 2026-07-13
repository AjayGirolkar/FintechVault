import Foundation
import OSLog

/// Fetches flags from the backend (a `feature_flags` table behind an Edge
/// Function), caches them with a TTL, and serves last-known-good on failure.
///
/// Transport is injected as a closure so this type has zero coupling to
/// `SupabaseREST` / `AppContainer` and stays trivially testable. Wire it in
/// `AppContainer` as:
///
///     lazy var featureFlags: any FeatureFlagProviding = RemoteFeatureFlagProvider { [rest] in
///         try await rest?.invokeFunctionReturning("feature-flags") ?? [:]
///     }
actor RemoteFeatureFlagProvider: FeatureFlagProviding {
    private let fetch: @Sendable () async throws -> [String: Bool]
    private let ttl: TimeInterval
    private var cache: [String: Bool] = [:]
    private var lastFetch: Date?

    init(ttl: TimeInterval = 300,
         fetch: @escaping @Sendable () async throws -> [String: Bool]) {
        self.ttl = ttl
        self.fetch = fetch
    }

    func isEnabled(_ flag: FeatureFlag) async -> Bool {
        await refreshIfStale()
        return cache[flag.rawValue] ?? flag.safeDefault
    }

    /// Refresh at most once per TTL. On failure, keep the existing cache
    /// (last-known-good); callers fall back to `safeDefault` only if we have
    /// never fetched successfully.
    private func refreshIfStale() async {
        if let last = lastFetch, Date().timeIntervalSince(last) < ttl { return }
        do {
            cache = try await fetch()
            lastFetch = Date()
        } catch {
            Log.featureFlags.error("flag refresh failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Force a refresh (e.g. on app foreground) ignoring the TTL.
    func invalidate() { lastFetch = nil }
}
