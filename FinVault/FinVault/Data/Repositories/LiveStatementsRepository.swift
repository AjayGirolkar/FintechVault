import Foundation

/// PostgREST-backed statements. Reads `public.statements` (non-deleted rows only); RLS scopes rows
/// to `auth.uid()`. Bare `date` periods parse through `DateOnly`; `closing_balance_minor` (paise)
/// converts to a major-unit `Money`.
///
/// Only the row is read here. The PDF lives in the private `statements` Storage bucket — `pdf_path`
/// holds the object key and a signed URL must be minted by an Edge Function, separate from this read.
/// The `statements` table is not seeded yet, so live reads return `[]` until an aggregate job (S8)
/// populates it. See `BACKEND_TODO.md` § Data layer migration.
struct LiveStatementsRepository: StatementsRepositorying {
    private let rest: SupabaseREST

    init(rest: SupabaseREST) {
        self.rest = rest
    }

    private struct StatementRow: Decodable {
        let id: UUID
        let ownerId: UUID
        let ownerName: String
        let periodStart: String   // bare `date`
        let periodEnd: String     // bare `date`
        let closingBalanceMinor: Int
        let currency: String
        let isPdfAvailable: Bool
    }

    func fetchStatements(for ownerID: UUID) async throws -> [Statement] {
        let rows: [StatementRow] = try await rest.select(
            from: "statements",
            query: [
                ("select", "*"),
                ("owner_id", "eq.\(ownerID.uuidString.lowercased())"),
                ("deleted_at", "is.null"),
                ("order", "period_end.desc")
            ]
        )
        return rows.compactMap(Self.statement(from:))
    }

    private static func statement(from row: StatementRow) -> Statement? {
        guard let periodStart = DateOnly.parse(row.periodStart),
              let periodEnd = DateOnly.parse(row.periodEnd) else { return nil }
        return Statement(
            id: row.id,
            ownerID: row.ownerId,
            ownerName: row.ownerName,
            periodStart: periodStart,
            periodEnd: periodEnd,
            closingBalance: Money(amount: Decimal(row.closingBalanceMinor) / 100, currencyCode: row.currency),
            isPDFAvailable: row.isPdfAvailable
        )
    }
}
