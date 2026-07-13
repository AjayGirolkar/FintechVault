import Foundation

/// Read-only flag evaluation. Injected like every other dependency so call
/// sites are testable with `StaticFeatureFlagProvider`.
protocol FeatureFlagProviding: Sendable {
    func isEnabled(_ flag: FeatureFlag) async -> Bool
}

/// Deterministic provider for tests, previews, and offline demo mode.
struct StaticFeatureFlagProvider: FeatureFlagProviding {
    var overrides: [FeatureFlag: Bool]

    init(_ overrides: [FeatureFlag: Bool] = [:]) { self.overrides = overrides }

    func isEnabled(_ flag: FeatureFlag) async -> Bool {
        overrides[flag] ?? flag.safeDefault
    }
}
