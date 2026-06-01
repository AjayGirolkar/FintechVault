import Foundation

/// PostgREST-backed goals. Reads `public.financial_goals` (note: table is `financial_goals`,
/// not `goals`) with linked holdings embedded via the `financial_goal_holdings` M:N table.
/// RLS scopes rows to `auth.uid()`.
///
/// `upsert` / `delete` stay stubbed until `SupabaseREST` gains write methods — see
/// `BACKEND_TODO.md` § Data layer migration.
struct LiveGoalsRepository: GoalsRepositorying {
    private let rest: SupabaseREST

    init(rest: SupabaseREST) {
        self.rest = rest
    }

    private struct GoalRow: Decodable {
        let id: UUID
        let icon: String
        let name: String
        let targetAmountMinor: Int
        let currentAmountMinor: Int
        let targetDate: String  // bare `date` column — parsed manually (decoder is .iso8601)
        let monthlyContributionMinor: Int
        let currency: String
        let financialGoalHoldings: [LinkRow]?

        struct LinkRow: Decodable { let holdingId: UUID }
    }

    func fetchAll() async throws -> [FinancialGoal] {
        let rows: [GoalRow] = try await rest.select(
            from: "financial_goals",
            query: [
                ("select", "*,financial_goal_holdings(holding_id)"),
                ("order", "target_date.asc")
            ]
        )
        return rows.map { row in
            FinancialGoal(
                id: row.id,
                icon: row.icon,
                name: row.name,
                targetAmount: Money(amount: Decimal(row.targetAmountMinor) / 100, currencyCode: row.currency),
                currentAmount: Money(amount: Decimal(row.currentAmountMinor) / 100, currencyCode: row.currency),
                targetDate: DateOnly.parse(row.targetDate) ?? Date(),
                monthlyContribution: Money(amount: Decimal(row.monthlyContributionMinor) / 100, currencyCode: row.currency),
                linkedHoldingIDs: (row.financialGoalHoldings ?? []).map(\.holdingId)
            )
        }
    }

    func upsert(_ goal: FinancialGoal) async throws -> FinancialGoal {
        throw NetworkError.invalidURL  // TODO: SupabaseREST.upsert + holdings link — next session
    }

    func delete(goalID: UUID) async throws {
        throw NetworkError.invalidURL  // TODO: SupabaseREST.delete — next session
    }
}
