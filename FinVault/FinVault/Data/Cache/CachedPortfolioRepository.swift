import Foundation

struct CachedPortfolioRepository: PortfolioRepositorying {
    private let live: LivePortfolioRepository
    private let cache: CacheStore

    init(live: LivePortfolioRepository, cache: CacheStore) {
        self.live = live
        self.cache = cache
    }

    func fetchSnapshot() async throws -> PortfolioSnapshot {
        do {
            let result = try await live.fetchSnapshot()
            try? await cache.save(result, forKey: CacheKey.portfolio)
            return result
        } catch where error.isNetworkOffline {
            if let cached: PortfolioSnapshot = try? await cache.load(PortfolioSnapshot.self, forKey: CacheKey.portfolio) {
                return cached
            }
            throw error
        }
    }
}
