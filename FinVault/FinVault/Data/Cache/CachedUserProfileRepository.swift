import Foundation

struct CachedUserProfileRepository: UserProfileRepositorying {
    private let live: LiveUserProfileRepository
    private let cache: CacheStore

    init(live: LiveUserProfileRepository, cache: CacheStore) {
        self.live = live
        self.cache = cache
    }

    func fetchProfile() async throws -> UserProfile {
        do {
            let result = try await live.fetchProfile()
            try? await cache.save(result, forKey: CacheKey.userProfile)
            return result
        } catch where error.isNetworkOffline {
            if let cached: UserProfile = try? await cache.load(UserProfile.self, forKey: CacheKey.userProfile) {
                return cached
            }
            throw error
        }
    }

    func updateProfile(_ profile: UserProfile) async throws {
        try await live.updateProfile(profile)
        try? await cache.clear(forKey: CacheKey.userProfile)
    }

    func fetchPaymentPreferences() async throws -> PaymentPreferences {
        do {
            let result = try await live.fetchPaymentPreferences()
            try? await cache.save(result, forKey: CacheKey.paymentPreferences)
            return result
        } catch where error.isNetworkOffline {
            if let cached: PaymentPreferences = try? await cache.load(PaymentPreferences.self, forKey: CacheKey.paymentPreferences) {
                return cached
            }
            throw error
        }
    }

    func updatePaymentPreferences(_ preferences: PaymentPreferences) async throws {
        try await live.updatePaymentPreferences(preferences)
        try? await cache.clear(forKey: CacheKey.paymentPreferences)
    }

    func fetchSupportTickets() async throws -> [SupportTicket] {
        do {
            let result = try await live.fetchSupportTickets()
            try? await cache.save(result, forKey: CacheKey.supportTickets)
            return result
        } catch where error.isNetworkOffline {
            if let cached: [SupportTicket] = try? await cache.load([SupportTicket].self, forKey: CacheKey.supportTickets) {
                return cached
            }
            throw error
        }
    }

    func saveSupportTicket(_ ticket: SupportTicket) async throws {
        try await live.saveSupportTicket(ticket)
        try? await cache.clear(forKey: CacheKey.supportTickets)
    }

    // No caching for destructive ops
    func deleteAllData() async throws {
        try await live.deleteAllData()
    }
}
