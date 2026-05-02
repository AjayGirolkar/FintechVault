import Foundation

struct CachedStatementsRepository: StatementsRepositorying {
    private let live: LiveStatementsRepository
    private let cache: CacheStore

    init(live: LiveStatementsRepository, cache: CacheStore) {
        self.live = live
        self.cache = cache
    }

    func fetchStatements(for ownerID: UUID) async throws -> [Statement] {
        let key = CacheKey.statements(ownerID: ownerID)
        do {
            let result = try await live.fetchStatements(for: ownerID)
            try? await cache.save(result, forKey: key)
            return result
        } catch where error.isNetworkOffline {
            if let cached: [Statement] = try? await cache.load([Statement].self, forKey: key) {
                return cached
            }
            throw error
        }
    }
}
