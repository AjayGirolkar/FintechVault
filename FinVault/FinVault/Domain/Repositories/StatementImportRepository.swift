import Foundation

/// Parses an `ImportSource` into reviewable transactions, fully on-device.
/// Concrete impl (`LiveStatementImportRepository`) wires the format detector, CSV/PDF
/// parsers, and Gmail source in later chunks.
protocol StatementImportRepositorying: Sendable {
    /// `password` is required only for protected PDF e-statements; ignored otherwise.
    /// Throws `VaultError` for wrong password, unsupported format, or no statements found.
    func parse(_ source: ImportSource, password: String?) async throws -> ImportResult
}

/// Narrow persistence port the import use case needs: detect already-stored rows (to skip
/// re-imports) and write the new ones. Kept separate from the read/sync surface so the use
/// case stays testable without SwiftData. `SwiftDataTransactionsStore` conforms.
protocol ImportTransactionStoring: Sendable {
    /// The subset of `candidateIDs` already persisted.
    func existingIDs(among candidateIDs: [UUID]) async throws -> Set<UUID>
    /// Persists locally-originated imported rows (insert or overwrite by id).
    func saveImported(_ transactions: [Transaction]) async throws
}
