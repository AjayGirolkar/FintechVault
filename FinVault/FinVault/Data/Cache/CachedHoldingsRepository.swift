import Foundation

struct CachedHoldingsRepository: HoldingsRepositorying {
    private let live: LiveHoldingsRepository
    private let cache: CacheStore

    init(live: LiveHoldingsRepository, cache: CacheStore) {
        self.live = live
        self.cache = cache
    }

    func fetchHoldings(for assetClass: AssetClass) async throws -> [Holding] {
        let key = CacheKey.holdings(assetClass: assetClass.rawValue)
        do {
            let result = try await live.fetchHoldings(for: assetClass)
            try? await cache.save(result, forKey: key)
            return result
        } catch where error.isNetworkOffline {
            if let cached: [Holding] = try? await cache.load([Holding].self, forKey: key) {
                return cached
            }
            throw error
        }
    }

    func fetchDetail(holdingID: UUID) async throws -> HoldingDetail {
        let key = CacheKey.holdingDetail(id: holdingID)
        do {
            let result = try await live.fetchDetail(holdingID: holdingID)
            try? await cache.save(result, forKey: key)
            return result
        } catch where error.isNetworkOffline {
            if let cached: HoldingDetail = try? await cache.load(HoldingDetail.self, forKey: key) {
                return cached
            }
            throw error
        }
    }
}
