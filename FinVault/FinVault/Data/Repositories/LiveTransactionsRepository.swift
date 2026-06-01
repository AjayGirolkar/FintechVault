import Foundation

/// PostgREST-backed transactions. Reads `public.transactions` (active rows — `deleted_at is null`),
/// newest-first, paginated via `limit`; RLS scopes rows to `auth.uid()`. `txn_direction` matches the
/// domain rawValue. The DB column is `ts` (timestamptz) → domain `date`.
///
/// `append` is a ledger write (server-mediated for integrity) and stays stubbed — see
/// `BACKEND_TODO.md` § Data layer migration.
struct LiveTransactionsRepository: TransactionsRepositorying {
    private let rest: SupabaseREST

    init(rest: SupabaseREST) {
        self.rest = rest
    }

    private struct TransactionRow: Decodable {
        let id: UUID
        let accountId: UUID
        let ts: Date
        let merchant: String
        let memo: String?
        let amountMinor: Int
        let currency: String
        let direction: String
    }

    func transactions(for accountID: UUID, limit: Int) async throws -> [Transaction] {
        let rows: [TransactionRow] = try await rest.select(
            from: "transactions",
            query: [
                ("select", "*"),
                ("account_id", "eq.\(accountID.uuidString.lowercased())"),
                ("deleted_at", "is.null"),
                ("order", "ts.desc"),
                ("limit", "\(limit)")
            ]
        )
        return rows.compactMap { row in
            guard let direction = Transaction.Direction(rawValue: row.direction) else { return nil }
            return Transaction(
                id: row.id,
                accountID: row.accountId,
                date: row.ts,
                merchant: row.merchant,
                memo: row.memo,
                amount: Money(amount: Decimal(row.amountMinor) / 100, currencyCode: row.currency),
                direction: direction
            )
        }
    }

    func append(_ transaction: Transaction) async throws {
        // Ledger write — server-mediated (Edge Function). Stub.
        throw NetworkError.invalidURL
    }
}
