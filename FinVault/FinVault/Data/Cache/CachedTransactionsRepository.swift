import Foundation

struct CachedTransactionsRepository: TransactionsRepositorying {
    private let live: LiveTransactionsRepository
    private let cache: CacheStore

    init(live: LiveTransactionsRepository, cache: CacheStore) {
        self.live = live
        self.cache = cache
    }

    func transactions(for accountID: UUID, limit: Int) async throws -> [Transaction] {
        let key = CacheKey.transactions(accountID: accountID, limit: limit)
        do {
            let result = try await live.transactions(for: accountID, limit: limit)
            try? await cache.save(result, forKey: key)
            return result
        } catch where error.isNetworkOffline {
            if let cached: [Transaction] = try? await cache.load([Transaction].self, forKey: key) {
                return cached
            }
            throw error
        }
    }

    // Write-through: pass through, then invalidate cached entries for the account
    func append(_ transaction: Transaction) async throws {
        try await live.append(transaction)
        // Invalidate cached transaction lists for this account so next fetch is fresh
        // We clear common limit values; on next online fetch they'll repopulate
        try? await cache.clear(forKey: CacheKey.transactions(accountID: transaction.accountID, limit: 20))
        try? await cache.clear(forKey: CacheKey.transactions(accountID: transaction.accountID, limit: 50))
        try? await cache.clear(forKey: CacheKey.transactions(accountID: transaction.accountID, limit: 100))
    }
}
