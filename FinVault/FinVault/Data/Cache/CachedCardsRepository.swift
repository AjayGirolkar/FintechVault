import Foundation

struct CachedCardsRepository: CardsRepositorying {
    private let live: LiveCardsRepository
    private let cache: CacheStore

    init(live: LiveCardsRepository, cache: CacheStore) {
        self.live = live
        self.cache = cache
    }

    func fetchAll() async throws -> [CreditCard] {
        do {
            let result = try await live.fetchAll()
            try? await cache.save(result, forKey: CacheKey.cards)
            return result
        } catch where error.isNetworkOffline {
            if let cached: [CreditCard] = try? await cache.load([CreditCard].self, forKey: CacheKey.cards) {
                return cached
            }
            throw error
        }
    }

    func fetchDetail(id: UUID) async throws -> CreditCard? {
        let key = CacheKey.cardDetail(id: id)
        do {
            let result = try await live.fetchDetail(id: id)
            if let result { try? await cache.save(result, forKey: key) }
            return result
        } catch where error.isNetworkOffline {
            if let card: CreditCard = (try? await cache.load(CreditCard.self, forKey: key)) ?? nil {
                return card
            }
            let all: [CreditCard]? = (try? await cache.load([CreditCard].self, forKey: CacheKey.cards)) ?? nil
            return all.flatMap { $0.first { $0.id == id } }
        }
    }

    // Never cache — sensitive PAN data
    func fetchPAN(cardID: UUID) async throws -> String {
        try await live.fetchPAN(cardID: cardID)
    }

    func recentTransactions(cardID: UUID, limit: Int) async throws -> [Transaction] {
        let key = CacheKey.cardTransactions(cardID: cardID, limit: limit)
        do {
            let result = try await live.recentTransactions(cardID: cardID, limit: limit)
            try? await cache.save(result, forKey: key)
            return result
        } catch where error.isNetworkOffline {
            if let cached: [Transaction] = try? await cache.load([Transaction].self, forKey: key) {
                return cached
            }
            throw error
        }
    }
}
