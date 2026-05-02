import Foundation

struct CachedOffersRepository: OffersRepositorying {
    private let live: LiveOffersRepository
    private let cache: CacheStore

    init(live: LiveOffersRepository, cache: CacheStore) {
        self.live = live
        self.cache = cache
    }

    func activeOffers(limit: Int) async throws -> [Offer] {
        do {
            let result = try await live.activeOffers(limit: limit)
            try? await cache.save(result, forKey: CacheKey.offers)
            return result
        } catch where error.isNetworkOffline {
            if let cached: [Offer] = try? await cache.load([Offer].self, forKey: CacheKey.offers) {
                return Array(cached.prefix(limit))
            }
            throw error
        }
    }
}
