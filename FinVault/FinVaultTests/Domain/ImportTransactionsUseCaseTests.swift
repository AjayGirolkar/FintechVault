import Foundation
import Testing
@testable import FinVault

/// Stub parser: returns a fixed `ImportResult`, ignoring the source/password.
private struct StubImportRepository: StatementImportRepositorying {
    let result: ImportResult
    func parse(_ source: ImportSource, password: String?) async throws -> ImportResult { result }
}

@Suite("ImportTransactionsUseCase")
struct ImportTransactionsUseCaseTests {

    private static let accountID = UUID()

    private static func parsed(
        merchant: String = "Swiggy",
        amount: Decimal = 250,
        date: Date = Date(timeIntervalSince1970: 1_700_000_000),
        direction: Transaction.Direction = .debit
    ) -> ParsedTransaction {
        ParsedTransaction(
            accountID: accountID,
            date: date,
            merchant: merchant,
            amount: Money(amount: amount, currencyCode: "INR"),
            direction: direction
        )
    }

    private static func makeStore() -> SwiftDataTransactionsStore {
        SwiftDataTransactionsStore(inMemory: true)
    }

    private static func useCase(_ rows: [ParsedTransaction], store: SwiftDataTransactionsStore, unparsed: Int = 0, inSourceDupes: Int = 0) -> ImportTransactionsUseCase {
        let result = ImportResult(parsed: rows, skippedDuplicates: inSourceDupes, unparsedLines: unparsed)
        return ImportTransactionsUseCase(repository: StubImportRepository(result: result), store: store)
    }

    // MARK: - First import writes new rows

    @Test func first_import_writes_all_rows() async throws {
        let store = Self.makeStore()
        let rows = [Self.parsed(merchant: "Swiggy"), Self.parsed(merchant: "Uber")]
        let sut = Self.useCase(rows, store: store)

        let summary = try await sut.execute(.file(URL(fileURLWithPath: "/tmp/x.csv")), password: nil)

        #expect(summary.imported == 2)
        #expect(summary.skippedDuplicates == 0)
        let persisted = try await store.transactions(for: Self.accountID, limit: 50)
        #expect(persisted.count == 2)
    }

    // MARK: - Re-import dedups (the milestone done-when)

    @Test func reimport_same_source_skips_all_and_store_unchanged() async throws {
        let store = Self.makeStore()
        let rows = [Self.parsed(merchant: "Swiggy"), Self.parsed(merchant: "Uber"), Self.parsed(merchant: "Amazon")]
        let sut = Self.useCase(rows, store: store)

        let first = try await sut.execute(.manual, password: nil)
        #expect(first.imported == 3)

        let second = try await sut.execute(.manual, password: nil)
        #expect(second.imported == 0)
        #expect(second.skippedDuplicates == 3)

        let persisted = try await store.transactions(for: Self.accountID, limit: 50)
        #expect(persisted.count == 3) // no duplicates created
    }

    // MARK: - In-batch duplicate collapse

    @Test func duplicate_rows_within_batch_are_collapsed() async throws {
        let store = Self.makeStore()
        // Two identical rows => identical dedup id => one write, one skipped.
        let dupe = Self.parsed(merchant: "Swiggy", amount: 250)
        let sut = Self.useCase([dupe, dupe], store: store)

        let summary = try await sut.execute(.manual, password: nil)
        #expect(summary.imported == 1)
        #expect(summary.skippedDuplicates == 1)
        let persisted = try await store.transactions(for: Self.accountID, limit: 50)
        #expect(persisted.count == 1)
    }

    // MARK: - Counts passthrough

    @Test func parse_stage_counts_pass_through() async throws {
        let store = Self.makeStore()
        let sut = Self.useCase([Self.parsed()], store: store, unparsed: 4, inSourceDupes: 2)

        let summary = try await sut.execute(.manual, password: nil)
        #expect(summary.imported == 1)
        #expect(summary.unparsedLines == 4)
        #expect(summary.skippedDuplicates == 2)
    }

    @Test func empty_parse_writes_nothing() async throws {
        let store = Self.makeStore()
        let sut = Self.useCase([], store: store, unparsed: 7)

        let summary = try await sut.execute(.manual, password: nil)
        #expect(summary.imported == 0)
        #expect(summary.unparsedLines == 7)
        let persisted = try await store.transactions(for: Self.accountID, limit: 50)
        #expect(persisted.isEmpty)
    }

    // MARK: - Dedup id semantics

    @Test func dedup_id_is_stable_and_field_sensitive() {
        let a = Self.parsed(merchant: "Swiggy", amount: 250)
        let same = Self.parsed(merchant: "  swiggy  ", amount: 250) // case/whitespace ignored
        let diffAmount = Self.parsed(merchant: "Swiggy", amount: 300)
        let diffDir = Self.parsed(merchant: "Swiggy", amount: 250, direction: .credit)

        #expect(a.id == same.id)
        #expect(a.id != diffAmount.id)
        #expect(a.id != diffDir.id)
    }

    @Test func to_transaction_preserves_fields_and_id() {
        let p = Self.parsed(merchant: "Zomato", amount: 199, direction: .debit)
        let txn = p.toTransaction()
        #expect(txn.id == p.id)
        #expect(txn.merchant == "Zomato")
        #expect(txn.amount.amount == 199)
        #expect(txn.direction == .debit)
        #expect(txn.accountID == Self.accountID)
    }

    @Test func category_auto_assigned_from_merchant() {
        #expect(Self.parsed(merchant: "Swiggy").category == .dining)
        #expect(Self.parsed(merchant: "Uber").category == .transport)
    }
}
