import Foundation
import SwiftData

/// Actor-isolated SwiftData store for offline-durable transactions.
///
/// `ModelContext` is **not** `Sendable`, so it is created and used exclusively
/// inside this actor and never handed across an actor boundary. Callers only ever
/// exchange the `Sendable` `Transaction` value type; mapping to/from
/// `TransactionEntity` happens here, on the actor.
actor SwiftDataTransactionsStore {
    private let container: ModelContainer
    private let context: ModelContext

    init(inMemory: Bool = false) {
        let schema = Schema([TransactionEntity.self])
        let config = ModelConfiguration(
            "FinVaultOfflineTransactions",
            schema: schema,
            isStoredInMemoryOnly: inMemory
        )
        do {
            let container = try ModelContainer(for: schema, configurations: [config])
            self.container = container
            let context = ModelContext(container)
            context.autosaveEnabled = false
            self.context = context
        } catch {
            // Mirrors CacheStore bootstrap: a non-recoverable schema/store failure.
            fatalError("SwiftDataTransactionsStore init failed: \(error)")
        }
    }

    // MARK: - Reads

    /// Persisted rows for an account, newest first, capped to `limit`.
    func transactions(for accountID: UUID, limit: Int) throws -> [Transaction] {
        let rows = try fetchRows(for: accountID)
        return rows.prefix(limit).map(Self.toDomain)
    }

    /// The most recent `fetchedAt` across this account's rows — `nil` when none cached.
    /// Used by the decorator to evaluate TTL freshness.
    func newestFetchedAt(for accountID: UUID) throws -> Date? {
        try fetchRows(for: accountID).map(\.fetchedAt).max()
    }

    // MARK: - Writes

    /// Server-authoritative write-through: upsert by `id` (remote row overwrites a
    /// local row with the same id), stamping every row with `fetchedAt`.
    func upsert(_ transactions: [Transaction], fetchedAt: Date) throws {
        for transaction in transactions {
            if let existing = try fetchRow(id: transaction.id) {
                Self.apply(transaction, fetchedAt: fetchedAt, to: existing)
            } else {
                context.insert(Self.toEntity(transaction, fetchedAt: fetchedAt))
            }
        }
        try context.save()
    }

    /// Insert/update a single locally-originated row (e.g. an optimistic append).
    func upsert(_ transaction: Transaction, fetchedAt: Date) throws {
        try upsert([transaction], fetchedAt: fetchedAt)
    }

    // MARK: - Fetch helpers (context-confined)

    private func fetchRows(for accountID: UUID) throws -> [TransactionEntity] {
        let target = accountID
        let descriptor = FetchDescriptor<TransactionEntity>(
            predicate: #Predicate<TransactionEntity> { $0.accountID == target },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        return try context.fetch(descriptor)
    }

    private func fetchRow(id: UUID) throws -> TransactionEntity? {
        let target = id
        var descriptor = FetchDescriptor<TransactionEntity>(
            predicate: #Predicate<TransactionEntity> { $0.id == target }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    // MARK: - Mapping (boundary: entity <-> Sendable struct)

    private static func toDomain(_ entity: TransactionEntity) -> Transaction {
        Transaction(
            id: entity.id,
            accountID: entity.accountID,
            date: entity.date,
            merchant: entity.merchant,
            memo: entity.memo,
            amount: Money(
                amount: Decimal(entity.minorUnits) / 100,
                currencyCode: entity.currencyCode
            ),
            direction: Transaction.Direction(rawValue: entity.direction) ?? .debit
        )
    }

    private static func toEntity(_ transaction: Transaction, fetchedAt: Date) -> TransactionEntity {
        TransactionEntity(
            id: transaction.id,
            accountID: transaction.accountID,
            date: transaction.date,
            merchant: transaction.merchant,
            memo: transaction.memo,
            currencyCode: transaction.amount.currencyCode,
            minorUnits: Self.minorUnits(of: transaction.amount),
            direction: transaction.direction.rawValue,
            fetchedAt: fetchedAt
        )
    }

    private static func apply(_ transaction: Transaction, fetchedAt: Date, to entity: TransactionEntity) {
        entity.accountID = transaction.accountID
        entity.date = transaction.date
        entity.merchant = transaction.merchant
        entity.memo = transaction.memo
        entity.currencyCode = transaction.amount.currencyCode
        entity.minorUnits = Self.minorUnits(of: transaction.amount)
        entity.direction = transaction.direction.rawValue
        entity.fetchedAt = fetchedAt
    }

    // MARK: - Import dedup support

    /// The subset of `candidateIDs` already persisted — lets the import use case skip
    /// rows from a re-imported statement instead of duplicating them.
    func existingIDs(among candidateIDs: [UUID]) throws -> Set<UUID> {
        var found: Set<UUID> = []
        for id in candidateIDs where try fetchRow(id: id) != nil {
            found.insert(id)
        }
        return found
    }

    /// Persists locally-originated imported rows. Reuses the id-keyed `upsert`, stamping
    /// `fetchedAt = now` so imported rows participate in the same TTL machinery as remote rows.
    func saveImported(_ transactions: [Transaction]) throws {
        try upsert(transactions, fetchedAt: Date())
    }

    /// Integer minor units (paise) — half-up rounding at scale 0 so exact currency
    /// decimals serialise without float drift.
    private static func minorUnits(of money: Money) -> Int {
        let handler = NSDecimalNumberHandler(
            roundingMode: .plain,
            scale: 0,
            raiseOnExactness: false,
            raiseOnOverflow: false,
            raiseOnUnderflow: false,
            raiseOnDivideByZero: false
        )
        return NSDecimalNumber(decimal: money.amount * 100)
            .rounding(accordingToBehavior: handler)
            .intValue
    }
}

// Cross-actor access makes these actor-isolated methods `async` at the call site,
// satisfying the `async throws` requirements of the import port.
extension SwiftDataTransactionsStore: ImportTransactionStoring {}
