import Foundation
import Testing
@testable import FinVault

/// Remote double that records calls and can be flipped to throw, to exercise the
/// offline-fallback and revalidation paths.
private actor MockRemoteTransactionsRepository: TransactionsRepositorying {
    private var rows: [Transaction]
    private(set) var transactionsCallCount = 0
    private(set) var appendCallCount = 0
    var shouldThrow = false

    init(rows: [Transaction] = []) {
        self.rows = rows
    }

    func setRows(_ rows: [Transaction]) { self.rows = rows }
    func setShouldThrow(_ value: Bool) { shouldThrow = value }

    func transactions(for accountID: UUID, limit: Int) async throws -> [Transaction] {
        transactionsCallCount += 1
        if shouldThrow { throw URLError(.notConnectedToInternet) }
        return Array(rows.filter { $0.accountID == accountID }.prefix(limit))
    }

    func append(_ transaction: Transaction) async throws {
        appendCallCount += 1
        if shouldThrow { throw URLError(.notConnectedToInternet) }
        rows.append(transaction)
    }
}

@Suite("OfflineTransactionsRepository")
struct OfflineTransactionsRepositoryTests {

    private static let accountID = UUID()

    private static func txn(
        id: UUID = UUID(),
        merchant: String = "Coffee House",
        amount: Decimal = 100,
        date: Date = .now,
        direction: Transaction.Direction = .debit
    ) -> Transaction {
        Transaction(
            id: id,
            accountID: accountID,
            date: date,
            merchant: merchant,
            memo: nil,
            amount: Money(amount: amount, currencyCode: "INR"),
            direction: direction
        )
    }

    private static func makeStore() -> SwiftDataTransactionsStore {
        SwiftDataTransactionsStore(inMemory: true)
    }

    // MARK: - Store round-trip

    @Test func store_round_trips_persist_then_fetch() async throws {
        let store = Self.makeStore()
        // Exact decimal: a Decimal float-literal (1234.56) carries Double drift, but the
        // store normalizes through integer minor units (paise), so the round-trip value is
        // exact. Compare against the exact decimal, not the drifting literal.
        let exact = Decimal(string: "1234.56")!
        let original = Self.txn(merchant: "Round Trip", amount: exact)

        try await store.upsert([original], fetchedAt: .now)
        let fetched = try await store.transactions(for: Self.accountID, limit: 20)

        #expect(fetched.count == 1)
        let row = try #require(fetched.first)
        #expect(row.id == original.id)
        #expect(row.merchant == "Round Trip")
        #expect(row.amount.amount == exact)
        #expect(row.amount.currencyCode == "INR")
        #expect(row.direction == .debit)
    }

    // MARK: - Write-through on read

    @Test func read_writes_through_remote_rows_to_store() async throws {
        let remoteRow = Self.txn(merchant: "From Server")
        let remote = MockRemoteTransactionsRepository(rows: [remoteRow])
        let store = Self.makeStore()
        let sut = OfflineTransactionsRepository(remote: remote, store: store)

        let result = try await sut.transactions(for: Self.accountID, limit: 20)
        #expect(result.map(\.id) == [remoteRow.id])

        // Row is now durable: fetched straight from the store.
        let persisted = try await store.transactions(for: Self.accountID, limit: 20)
        #expect(persisted.map(\.id) == [remoteRow.id])
    }

    @Test func fresh_cache_is_served_without_hitting_remote() async throws {
        let cachedRow = Self.txn(merchant: "Cached")
        let remote = MockRemoteTransactionsRepository(rows: [cachedRow])
        let store = Self.makeStore()
        // Long TTL so the just-written row is considered fresh.
        let sut = OfflineTransactionsRepository(remote: remote, store: store, maxAge: 10_000)

        _ = try await sut.transactions(for: Self.accountID, limit: 20) // populates + 1 remote call
        let secondCount = await remote.transactionsCallCount
        #expect(secondCount == 1)

        _ = try await sut.transactions(for: Self.accountID, limit: 20) // should serve from cache
        let finalCount = await remote.transactionsCallCount
        #expect(finalCount == 1)
    }

    // MARK: - TTL expiry triggers revalidation

    @Test func expired_ttl_triggers_remote_revalidation() async throws {
        let row = Self.txn(merchant: "Stale")
        let remote = MockRemoteTransactionsRepository(rows: [row])
        let store = Self.makeStore()
        // Drive time forward past maxAge on the second read.
        let clock = TestClock(start: Date(timeIntervalSince1970: 1_000))
        let sut = OfflineTransactionsRepository(
            remote: remote,
            store: store,
            maxAge: 60,
            now: { clock.current }
        )

        _ = try await sut.transactions(for: Self.accountID, limit: 20)
        #expect(await remote.transactionsCallCount == 1)

        clock.advance(by: 120) // exceeds 60s TTL
        _ = try await sut.transactions(for: Self.accountID, limit: 20)
        #expect(await remote.transactionsCallCount == 2)
    }

    // MARK: - Offline fallback

    @Test func remote_failure_returns_last_known_rows() async throws {
        let row = Self.txn(merchant: "Last Known")
        let remote = MockRemoteTransactionsRepository(rows: [row])
        let store = Self.makeStore()
        let sut = OfflineTransactionsRepository(remote: remote, store: store, maxAge: 0)

        // First read populates the store (maxAge 0 => always revalidates).
        _ = try await sut.transactions(for: Self.accountID, limit: 20)

        // Remote now offline: fall back to persisted rows.
        await remote.setShouldThrow(true)
        let result = try await sut.transactions(for: Self.accountID, limit: 20)
        #expect(result.map(\.id) == [row.id])
    }

    @Test func remote_failure_with_empty_store_rethrows() async throws {
        let remote = MockRemoteTransactionsRepository(rows: [])
        await remote.setShouldThrow(true)
        let store = Self.makeStore()
        let sut = OfflineTransactionsRepository(remote: remote, store: store)

        await #expect(throws: URLError.self) {
            _ = try await sut.transactions(for: Self.accountID, limit: 20)
        }
    }

    // MARK: - Server-authoritative conflict resolution

    @Test func server_authoritative_overwrite_on_conflicting_id() async throws {
        let sharedID = UUID()
        let store = Self.makeStore()
        // Seed a stale local row.
        let local = Self.txn(id: sharedID, merchant: "Local Stale", amount: 10)
        try await store.upsert([local], fetchedAt: Date(timeIntervalSince1970: 0))

        // Remote returns a newer row with the SAME id but different fields.
        let serverRow = Self.txn(id: sharedID, merchant: "Server Truth", amount: 999)
        let remote = MockRemoteTransactionsRepository(rows: [serverRow])
        let sut = OfflineTransactionsRepository(remote: remote, store: store, maxAge: 0)

        let result = try await sut.transactions(for: Self.accountID, limit: 20)
        #expect(result.count == 1)
        let row = try #require(result.first)
        #expect(row.merchant == "Server Truth")
        #expect(row.amount.amount == 999)

        // No duplicate row was created.
        let persisted = try await store.transactions(for: Self.accountID, limit: 20)
        #expect(persisted.filter { $0.id == sharedID }.count == 1)
    }

    // MARK: - Append

    @Test func append_persists_locally_then_forwards_to_remote() async throws {
        let remote = MockRemoteTransactionsRepository(rows: [])
        let store = Self.makeStore()
        let sut = OfflineTransactionsRepository(remote: remote, store: store)

        let new = Self.txn(merchant: "New Payment")
        try await sut.append(new)

        #expect(await remote.appendCallCount == 1)
        let persisted = try await store.transactions(for: Self.accountID, limit: 20)
        #expect(persisted.map(\.id).contains(new.id))
    }
}

/// Minimal monotonic clock for TTL tests (no real sleeping).
private final class TestClock: @unchecked Sendable {
    private(set) var current: Date
    init(start: Date) { current = start }
    func advance(by seconds: TimeInterval) { current = current.addingTimeInterval(seconds) }
}
