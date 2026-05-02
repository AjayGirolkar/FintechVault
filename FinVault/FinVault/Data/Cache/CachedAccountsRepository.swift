import Foundation

struct CachedAccountsRepository: AccountsRepositorying {
    private let live: LiveAccountsRepository
    private let cache: CacheStore

    init(live: LiveAccountsRepository, cache: CacheStore) {
        self.live = live
        self.cache = cache
    }

    func fetchAccounts() async throws -> [Account] {
        do {
            let result = try await live.fetchAccounts()
            try? await cache.save(result, forKey: CacheKey.accounts)
            return result
        } catch where error.isNetworkOffline {
            if let cached: [Account] = try? await cache.load([Account].self, forKey: CacheKey.accounts) {
                return cached
            }
            throw error
        }
    }

    func balanceHistory(for accountID: UUID, days: Int) async throws -> [BalancePoint] {
        let key = CacheKey.balanceHistory(accountID: accountID, days: days)
        do {
            let result = try await live.balanceHistory(for: accountID, days: days)
            try? await cache.save(result, forKey: key)
            return result
        } catch where error.isNetworkOffline {
            if let cached: [BalancePoint] = try? await cache.load([BalancePoint].self, forKey: key) {
                return cached
            }
            throw error
        }
    }

    func netWorthHistory(days: Int) async throws -> [BalancePoint] {
        let key = CacheKey.netWorthHistory(days: days)
        do {
            let result = try await live.netWorthHistory(days: days)
            try? await cache.save(result, forKey: key)
            return result
        } catch where error.isNetworkOffline {
            if let cached: [BalancePoint] = try? await cache.load([BalancePoint].self, forKey: key) {
                return cached
            }
            throw error
        }
    }

    // Write-through: no cache for mutating ops
    func applyTransfer(from sourceID: UUID, to destinationID: UUID, amount: Money) async throws {
        try await live.applyTransfer(from: sourceID, to: destinationID, amount: amount)
    }
}
