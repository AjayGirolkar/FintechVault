import Foundation

/// PostgREST-backed accounts. Reads `public.accounts`; RLS scopes rows to `auth.uid()`.
///
/// `applyTransfer` invokes the `transfer` Edge Function (atomic ledger op — migration 0010's
/// `execute_transfer` RPC writes the debit/credit, both transaction rows, the audit event, and the
/// idempotency record in one Postgres transaction). `balanceHistory` reads `balance_history` for one
/// account; `netWorthHistory` reads all of the user's rows and sums per day (client-side aggregation —
/// no RPC needed). See `BACKEND_TODO.md` § Data layer migration.
struct LiveAccountsRepository: AccountsRepositorying {
    private let rest: SupabaseREST

    init(rest: SupabaseREST) {
        self.rest = rest
    }

    private struct AccountRow: Decodable {
        let id: UUID
        let kind: String
        let displayName: String
        let accountNumberSuffix: String
        let balanceMinor: Int
        let currency: String
    }

    /// `balance_history` row: `as_of_date` is a bare `date` (decoder is ISO8601 → parse as String).
    private struct BalanceRow: Decodable {
        let asOfDate: String
        let balanceMinor: Int
        let currency: String
    }

    func fetchAccounts() async throws -> [Account] {
        let rows: [AccountRow] = try await rest.select(
            from: "accounts",
            query: [("select", "*"), ("order", "created_at.asc")]
        )
        return rows.compactMap { row in
            guard let kind = Account.Kind(rawValue: row.kind) else { return nil }
            return Account(
                id: row.id,
                kind: kind,
                displayName: row.displayName,
                accountNumberSuffix: row.accountNumberSuffix,
                balance: Money(amount: Decimal(row.balanceMinor) / 100, currencyCode: row.currency)
            )
        }
    }

    func balanceHistory(for accountID: UUID, days: Int) async throws -> [BalancePoint] {
        // Fetch the most-recent `days` snapshots, then reverse to chronological (asc) order.
        let rows: [BalanceRow] = try await rest.select(
            from: "balance_history",
            query: [
                ("select", "as_of_date,balance_minor,currency"),
                ("account_id", "eq.\(accountID.uuidString.lowercased())"),
                ("order", "as_of_date.desc"),
                ("limit", "\(days)")
            ]
        )
        return Array(rows.compactMap(Self.point(from:)).reversed())
    }

    func netWorthHistory(days: Int) async throws -> [BalancePoint] {
        // RLS scopes rows to the user; sum across all accounts per day, client-side.
        let rows: [BalanceRow] = try await rest.select(
            from: "balance_history",
            query: [
                ("select", "as_of_date,balance_minor,currency"),
                ("order", "as_of_date.asc")
            ]
        )
        var totals: [String: (minor: Int, currency: String)] = [:]
        var dayOrder: [String] = []
        for row in rows {
            if totals[row.asOfDate] == nil { dayOrder.append(row.asOfDate) }
            let prev = totals[row.asOfDate]
            totals[row.asOfDate] = (minor: (prev?.minor ?? 0) + row.balanceMinor,
                                    currency: prev?.currency ?? row.currency)
        }
        let points: [BalancePoint] = dayOrder.compactMap { key in
            guard let date = DateOnly.parse(key), let agg = totals[key] else { return nil }
            return BalancePoint(date: date, balance: Money(amount: Decimal(agg.minor) / 100, currencyCode: agg.currency))
        }
        return Array(points.suffix(days))
    }

    private static func point(from row: BalanceRow) -> BalancePoint? {
        guard let date = DateOnly.parse(row.asOfDate) else { return nil }
        return BalancePoint(date: date, balance: Money(amount: Decimal(row.balanceMinor) / 100, currencyCode: row.currency))
    }

    func applyTransfer(from sourceID: UUID, to destinationID: UUID, amount: Money) async throws {
        let key = UUID().uuidString
        let body = TransferBody(
            sourceId: sourceID,
            destinationId: destinationID,
            amountMinor: amount.minorUnits,
            currency: amount.currencyCode,
            memo: nil,
            idempotencyKey: key
        )
        try await rest.invokeFunction("transfer", body: body, idempotencyKey: key)
    }

    private struct TransferBody: Encodable {
        let sourceId: UUID
        let destinationId: UUID
        let amountMinor: Int
        let currency: String
        let memo: String?
        let idempotencyKey: String
    }
}
