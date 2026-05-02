import Foundation

struct CachedNotificationsRepository: NotificationsRepositorying {
    private let live: LiveNotificationsRepository
    private let cache: CacheStore

    init(live: LiveNotificationsRepository, cache: CacheStore) {
        self.live = live
        self.cache = cache
    }

    func fetchAll() async throws -> [AppNotification] {
        do {
            let result = try await live.fetchAll()
            try? await cache.save(result, forKey: CacheKey.notifications)
            return result
        } catch where error.isNetworkOffline {
            if let cached: [AppNotification] = try? await cache.load([AppNotification].self, forKey: CacheKey.notifications) {
                return cached
            }
            throw error
        }
    }

    func unreadCount() async throws -> Int {
        do {
            return try await live.unreadCount()
        } catch where error.isNetworkOffline {
            // Derive from cached notification list
            let cached = try? await cache.load([AppNotification].self, forKey: CacheKey.notifications)
            return cached?.filter { !$0.isRead }.count ?? 0
        }
    }

    // Write-through: pass through, invalidate so next fetch is fresh
    func markRead(id: UUID) async throws {
        try await live.markRead(id: id)
        try? await cache.clear(forKey: CacheKey.notifications)
    }

    func markAllRead() async throws {
        try await live.markAllRead()
        try? await cache.clear(forKey: CacheKey.notifications)
    }
}
