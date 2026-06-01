import Foundation

/// PostgREST-backed accounts. Reads `public.accounts`; RLS scopes rows to `auth.uid()`.
///
/// `balanceHistory` / `netWorthHistory` / `applyTransfer` stay stubbed this pass —
/// the first two need the `balance_history` table read with bare-`date` parsing
/// (shared decoder is `.iso8601`) plus net-worth aggregation, and transfers are a
/// server-mediated ledger op (Edge Function). See `BACKEND_TODO.md` § Data layer migration.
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
        // TODO: read balance_history (account_id eq, order as_of_date) — needs bare-date
        // parsing since the shared decoder is .iso8601. Next session.
        []
    }

    func netWorthHistory(days: Int) async throws -> [BalancePoint] {
        // TODO: aggregate balance_history across accounts per day → RPC/view. Next session.
        []
    }

    func applyTransfer(from sourceID: UUID, to destinationID: UUID, amount: Money) async throws {
        // Mutating ledger op — must be server-mediated (Edge Function `transfer`, S8). Stub.
        throw NetworkError.invalidURL
    }
}
