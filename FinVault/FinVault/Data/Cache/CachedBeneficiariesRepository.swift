import Foundation

struct CachedBeneficiariesRepository: BeneficiariesRepositorying {
    private let live: LiveBeneficiariesRepository
    private let cache: CacheStore

    init(live: LiveBeneficiariesRepository, cache: CacheStore) {
        self.live = live
        self.cache = cache
    }

    func fetchAll() async throws -> [Beneficiary] {
        do {
            let result = try await live.fetchAll()
            try? await cache.save(result, forKey: CacheKey.beneficiaries)
            return result
        } catch where error.isNetworkOffline {
            if let cached: [Beneficiary] = try? await cache.load([Beneficiary].self, forKey: CacheKey.beneficiaries) {
                return cached
            }
            throw error
        }
    }

    func recentPayees(limit: Int) async throws -> [Beneficiary] {
        do {
            let result = try await live.recentPayees(limit: limit)
            // Store full list so offline can derive any limit
            try? await cache.save(result, forKey: CacheKey.beneficiaries)
            return result
        } catch where error.isNetworkOffline {
            if let cached: [Beneficiary] = try? await cache.load([Beneficiary].self, forKey: CacheKey.beneficiaries) {
                return Array(cached.prefix(limit))
            }
            throw error
        }
    }

    func add(_ beneficiary: Beneficiary) async throws {
        try await live.add(beneficiary)
        try? await cache.clear(forKey: CacheKey.beneficiaries)
    }

    func update(_ beneficiary: Beneficiary) async throws {
        try await live.update(beneficiary)
        try? await cache.clear(forKey: CacheKey.beneficiaries)
    }

    func remove(id: UUID) async throws {
        try await live.remove(id: id)
        try? await cache.clear(forKey: CacheKey.beneficiaries)
    }

    func setFavourite(id: UUID, isFavourite: Bool) async throws {
        try await live.setFavourite(id: id, isFavourite: isFavourite)
        try? await cache.clear(forKey: CacheKey.beneficiaries)
    }
}
