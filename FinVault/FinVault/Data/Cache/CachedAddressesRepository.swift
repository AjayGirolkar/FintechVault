import Foundation

struct CachedAddressesRepository: AddressesRepositorying {
    private let live: LiveAddressesRepository
    private let cache: CacheStore

    init(live: LiveAddressesRepository, cache: CacheStore) {
        self.live = live
        self.cache = cache
    }

    func fetchAll() async throws -> [Address] {
        do {
            let result = try await live.fetchAll()
            try? await cache.save(result, forKey: CacheKey.addresses)
            return result
        } catch where error.isNetworkOffline {
            if let cached: [Address] = try? await cache.load([Address].self, forKey: CacheKey.addresses) {
                return cached
            }
            throw error
        }
    }

    func upsert(_ address: Address) async throws {
        try await live.upsert(address)
        try? await cache.clear(forKey: CacheKey.addresses)
    }

    func delete(id: UUID) async throws {
        try await live.delete(id: id)
        try? await cache.clear(forKey: CacheKey.addresses)
    }

    func setPrimary(id: UUID) async throws {
        try await live.setPrimary(id: id)
        try? await cache.clear(forKey: CacheKey.addresses)
    }
}
