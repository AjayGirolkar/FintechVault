import Foundation

struct CachedMandatesRepository: MandatesRepositorying {
    private let live: LiveMandatesRepository
    private let cache: CacheStore

    init(live: LiveMandatesRepository, cache: CacheStore) {
        self.live = live
        self.cache = cache
    }

    func fetchAll() async throws -> [AutopayMandate] {
        do {
            let result = try await live.fetchAll()
            try? await cache.save(result, forKey: CacheKey.mandates)
            return result
        } catch where error.isNetworkOffline {
            if let cached: [AutopayMandate] = try? await cache.load([AutopayMandate].self, forKey: CacheKey.mandates) {
                return cached
            }
            throw error
        }
    }

    func fetchDetail(id: UUID) async throws -> AutopayMandate? {
        do {
            return try await live.fetchDetail(id: id)
        } catch where error.isNetworkOffline {
            let cached = try? await cache.load([AutopayMandate].self, forKey: CacheKey.mandates)
            return cached?.first { $0.id == id }
        }
    }

    func create(_ request: NewMandateRequest) async throws -> AutopayMandate {
        let result = try await live.create(request)
        try? await cache.clear(forKey: CacheKey.mandates)
        return result
    }

    func revoke(id: UUID) async throws {
        try await live.revoke(id: id)
        try? await cache.clear(forKey: CacheKey.mandates)
    }
}
