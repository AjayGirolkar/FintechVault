import Foundation

/// Where an import originates. Phase 1 is user-supplied data only — no bank/aggregator
/// integration — so every source resolves to on-device parsing.
enum ImportSource: Sendable, Equatable {
    case manual
    case file(URL)
    case gmail(messageID: String)
}

/// Indian bank statement layouts the parsers recognise. `generic` is the column/regex
/// fallback when a statement doesn't match a known bank.
enum BankFormat: String, Sendable, CaseIterable {
    case hdfc, icici, sbi, axis, kotak, generic
}

/// A transaction extracted from an import source, awaiting user confirmation on the
/// review screen. Maps 1:1 to a `Transaction` via `toTransaction()` once kept.
///
/// `id` is a deterministic dedup id (UUID v5) derived from the row's content, so the
/// same statement row always produces the same id across re-imports.
struct ParsedTransaction: Identifiable, Hashable, Sendable {
    let id: UUID
    let accountID: UUID
    let date: Date
    let merchant: String
    let memo: String?
    let amount: Money
    let direction: Transaction.Direction
    /// Auto-assigned from the merchant; editable on the review screen before save.
    var category: SpendCategory
    /// Review-screen toggle for which rows to actually import. Defaults to `true`.
    var keep: Bool

    init(
        accountID: UUID,
        date: Date,
        merchant: String,
        memo: String? = nil,
        amount: Money,
        direction: Transaction.Direction,
        category: SpendCategory? = nil,
        keep: Bool = true
    ) {
        self.accountID = accountID
        self.date = date
        self.merchant = merchant
        self.memo = memo
        self.amount = amount
        self.direction = direction
        self.category = category ?? MerchantCategorizer.category(for: merchant)
        self.keep = keep
        self.id = ParsedTransaction.dedupID(
            accountID: accountID,
            date: date,
            amount: amount,
            merchant: merchant,
            direction: direction
        )
    }

    /// The confirmed domain value, ready for the offline store. Reuses the stable
    /// dedup `id` so the store's id-keyed upsert collapses re-imports for free.
    func toTransaction() -> Transaction {
        Transaction(
            id: id,
            accountID: accountID,
            date: date,
            merchant: merchant,
            memo: memo,
            amount: amount,
            direction: direction
        )
    }
}

extension ParsedTransaction {
    /// Deterministic dedup id: `UUIDv5(ns, "accountID|day|minorUnits|merchant|direction")`.
    ///
    /// Date is reduced to a UTC calendar day (statements carry no time) and the merchant
    /// is normalised, so cosmetic differences don't defeat dedup while genuinely distinct
    /// rows (different amount/day/direction) still get distinct ids.
    static func dedupID(
        accountID: UUID,
        date: Date,
        amount: Money,
        merchant: String,
        direction: Transaction.Direction
    ) -> UUID {
        let name = [
            accountID.uuidString,
            dayKey(date),
            String(amount.minorUnits),
            normalizeMerchant(merchant),
            direction.rawValue
        ].joined(separator: "|")
        return UUIDv5.generate(namespace: .finVaultImportNamespace, name: name)
    }

    /// Lowercased, whitespace-collapsed merchant for stable id derivation.
    static func normalizeMerchant(_ merchant: String) -> String {
        merchant
            .lowercased()
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    /// UTC `yyyy-MM-dd` key — deterministic across time zones and runs.
    static func dayKey(_ date: Date) -> String { dayFormatter.string(from: date) }

    private static let dayFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.formatOptions = [.withFullDate]
        return formatter
    }()
}

/// Output of a single parse pass over an `ImportSource` (before user confirmation).
struct ImportResult: Sendable, Equatable {
    /// Unique rows the parser recovered, deduped within this source.
    let parsed: [ParsedTransaction]
    /// Rows collapsed as duplicates *within this source* (same dedup id seen twice).
    let skippedDuplicates: Int
    /// Lines the parser saw but could not interpret as a transaction.
    let unparsedLines: Int
}

/// Result of importing into the store, surfaced to the UI after save.
struct ImportSummary: Sendable, Equatable {
    /// New rows written to the store.
    let imported: Int
    /// Rows skipped because they already exist (re-import) or were in-source duplicates.
    let skippedDuplicates: Int
    /// Lines the parser could not interpret.
    let unparsedLines: Int
}
