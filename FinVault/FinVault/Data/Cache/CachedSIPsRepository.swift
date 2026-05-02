import Foundation

struct CachedSIPsRepository: SIPsRepositorying {
    private let live: LiveSIPsRepository
    private let cache: CacheStore

    init(live: LiveSIPsRepository, cache: CacheStore) {
        self.live = live
        self.cache = cache
    }

    func fetchAll() async throws -> [SIP] {
        do {
            let result = try await live.fetchAll()
            try? await cache.save(result, forKey: CacheKey.sips)
            return result
        } catch where error.isNetworkOffline {
            if let cached: [SIP] = try? await cache.load([SIP].self, forKey: CacheKey.sips) {
                return cached
            }
            throw error
        }
    }

    func fetchDetail(sipID: UUID) async throws -> SIP {
        // Try cache list first to avoid extra network call
        if let cached: [SIP] = try? await cache.load([SIP].self, forKey: CacheKey.sips),
           let match = cached.first(where: { $0.id == sipID }) {
            // Still fetch live in background would be ideal; for now return cached when offline
        }
        do {
            return try await live.fetchDetail(sipID: sipID)
        } catch where error.isNetworkOffline {
            if let cached: [SIP] = try? await cache.load([SIP].self, forKey: CacheKey.sips),
               let match = cached.first(where: { $0.id == sipID }) {
                return match
            }
            throw error
        }
    }

    func updateStatus(_ status: SIP.Status, sipID: UUID) async throws -> SIP {
        let result = try await live.updateStatus(status, sipID: sipID)
        try? await cache.clear(forKey: CacheKey.sips)
        return result
    }
}
