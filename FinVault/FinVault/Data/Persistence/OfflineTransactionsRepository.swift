import Foundation
import OSLog

/// Durable-offline decorator over a remote `TransactionsRepositorying`, backed by a
/// SwiftData store. Cache-first reads with TTL-gated revalidation and server-authoritative
/// write-through; falls back to last-known persisted rows when the remote is unreachable.
///
/// Opt-in only (wired behind `FINVAULT_OFFLINE=1`) so default app behaviour is unchanged.
struct OfflineTransactionsRepository: TransactionsRepositorying {
    private let remote: any TransactionsRepositorying
    private let store: SwiftDataTransactionsStore
    private let maxAge: TimeInterval
    private let now: @Sendable () -> Date

    init(
        remote: any TransactionsRepositorying,
        store: SwiftDataTransactionsStore,
        maxAge: TimeInterval = 300,
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.remote = remote
        self.store = store
        self.maxAge = maxAge
        self.now = now
    }

    func transactions(for accountID: UUID, limit: Int) async throws -> [Transaction] {
        let cached = (try? await store.transactions(for: accountID, limit: limit)) ?? []

        // Cache-first: serve fresh-enough persisted rows without touching the network.
        if !cached.isEmpty, try await isFresh(for: accountID) {
            return cached
        }

        // Stale, empty, or unknown freshness: revalidate from remote and write-through.
        do {
            let remoteRows = try await remote.transactions(for: accountID, limit: limit)
            // Server-authoritative: remote rows overwrite local rows with the same id.
            try? await store.upsert(remoteRows, fetchedAt: now())
            return remoteRows
        } catch {
            // Offline fallback: return last-known persisted rows when we have them.
            if !cached.isEmpty {
                Logger.data.notice("Offline txn read: remote failed, serving \(cached.count, privacy: .public) cached rows")
                return cached
            }
            throw error
        }
    }

    func append(_ transaction: Transaction) async throws {
        // Persist locally first so the row survives even if the remote write is retried later.
        try? await store.upsert(transaction, fetchedAt: now())
        try await remote.append(transaction)
    }

    private func isFresh(for accountID: UUID) async throws -> Bool {
        guard let fetchedAt = try await store.newestFetchedAt(for: accountID) else { return false }
        return now().timeIntervalSince(fetchedAt) < maxAge
    }
}
