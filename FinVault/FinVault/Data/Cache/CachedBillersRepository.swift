import Foundation

struct CachedBillersRepository: BillersRepositorying {
    private let live: LiveBillersRepository
    private let cache: CacheStore

    init(live: LiveBillersRepository, cache: CacheStore) {
        self.live = live
        self.cache = cache
    }

    func savedBills() async throws -> [SavedBill] {
        do {
            let result = try await live.savedBills()
            try? await cache.save(result, forKey: CacheKey.billersSaved)
            return result
        } catch where error.isNetworkOffline {
            if let cached: [SavedBill] = try? await cache.load([SavedBill].self, forKey: CacheKey.billersSaved) {
                return cached
            }
            throw error
        }
    }

    func billers(in category: Biller.Category) async throws -> [Biller] {
        let key = CacheKey.billers(category: category.rawValue)
        do {
            let result = try await live.billers(in: category)
            try? await cache.save(result, forKey: key)
            return result
        } catch where error.isNetworkOffline {
            if let cached: [Biller] = try? await cache.load([Biller].self, forKey: key) {
                return cached
            }
            throw error
        }
    }

    // Real-time fetch — never cache
    func fetchBill(billerID: UUID, consumerNumber: String) async throws -> BillFetchResult {
        try await live.fetchBill(billerID: billerID, consumerNumber: consumerNumber)
    }
}
