import Foundation

protocol ImportTransactionsUseCasing: Sendable {
    func execute(_ source: ImportSource, password: String?) async throws -> ImportSummary
}

/// Parse → dedup → persist. Parsed rows already carry a deterministic dedup id, so a
/// re-import of the same statement matches existing store rows and is skipped rather than
/// duplicated. Returns counts for the review/summary UI.
struct ImportTransactionsUseCase: ImportTransactionsUseCasing {
    let repository: any StatementImportRepositorying
    let store: any ImportTransactionStoring

    func execute(_ source: ImportSource, password: String? = nil) async throws -> ImportSummary {
        let result = try await repository.parse(source, password: password)

        // Collapse any duplicate ids that survived within the parsed batch, keeping first.
        var seen = Set<UUID>()
        let candidates = result.parsed.filter { seen.insert($0.id).inserted }
        let inBatchDuplicates = result.parsed.count - candidates.count

        guard !candidates.isEmpty else {
            return ImportSummary(
                imported: 0,
                skippedDuplicates: result.skippedDuplicates + inBatchDuplicates,
                unparsedLines: result.unparsedLines
            )
        }

        let existing = try await store.existingIDs(among: candidates.map(\.id))
        let newRows = candidates.filter { !existing.contains($0.id) }

        if !newRows.isEmpty {
            try await store.saveImported(newRows.map { $0.toTransaction() })
        }

        return ImportSummary(
            imported: newRows.count,
            skippedDuplicates: result.skippedDuplicates + inBatchDuplicates + existing.count,
            unparsedLines: result.unparsedLines
        )
    }
}
