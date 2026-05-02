import Foundation

struct CachedGoalsRepository: GoalsRepositorying {
    private let live: LiveGoalsRepository
    private let cache: CacheStore

    init(live: LiveGoalsRepository, cache: CacheStore) {
        self.live = live
        self.cache = cache
    }

    func fetchAll() async throws -> [FinancialGoal] {
        do {
            let result = try await live.fetchAll()
            try? await cache.save(result, forKey: CacheKey.goals)
            return result
        } catch where error.isNetworkOffline {
            if let cached: [FinancialGoal] = try? await cache.load([FinancialGoal].self, forKey: CacheKey.goals) {
                return cached
            }
            throw error
        }
    }

    func upsert(_ goal: FinancialGoal) async throws -> FinancialGoal {
        let result = try await live.upsert(goal)
        try? await cache.clear(forKey: CacheKey.goals)
        return result
    }

    func delete(goalID: UUID) async throws {
        try await live.delete(goalID: goalID)
        try? await cache.clear(forKey: CacheKey.goals)
    }
}
