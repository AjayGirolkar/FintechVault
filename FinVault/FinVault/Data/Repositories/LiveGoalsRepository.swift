import Foundation

/// PostgREST-backed goals. Reads `public.financial_goals` (note: table is `financial_goals`,
/// not `goals`) with linked holdings embedded via the `financial_goal_holdings` M:N table.
/// RLS scopes rows to `auth.uid()`.
///
/// `upsert` writes the goal row (PostgREST upsert on PK `id`) then re-syncs the
/// `financial_goal_holdings` M:N links (clear + re-insert). `delete` removes the row; its links
/// cascade via the FK. Owner INSERT/UPDATE/DELETE policies exist in migration 0009.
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
        let userID = try await rest.currentUserID()
        let currency = goal.targetAmount.currencyCode
        let body = GoalUpsert(
            id: goal.id,
            userId: userID,
            icon: goal.icon,
            name: goal.name,
            targetAmountMinor: goal.targetAmount.minorUnits,
            currentAmountMinor: goal.currentAmount.minorUnits,
            targetDate: DateOnly.format(goal.targetDate),
            monthlyContributionMinor: goal.monthlyContribution.minorUnits,
            currency: currency
        )
        try await rest.insert(into: "financial_goals", body, upsert: true)

        // Re-sync the M:N links: clear the existing set, then insert the current one.
        let goalFilter = "eq.\(goal.id.uuidString.lowercased())"
        try await rest.delete(from: "financial_goal_holdings", match: [("goal_id", goalFilter)])
        if !goal.linkedHoldingIDs.isEmpty {
            let links = goal.linkedHoldingIDs.map { GoalHoldingLink(goalId: goal.id, holdingId: $0) }
            try await rest.insert(into: "financial_goal_holdings", links)
        }
        return goal
    }

    func delete(goalID: UUID) async throws {
        // financial_goal_holdings rows cascade via the FK ON DELETE CASCADE.
        try await rest.delete(
            from: "financial_goals",
            match: [("id", "eq.\(goalID.uuidString.lowercased())")]
        )
    }

    private struct GoalUpsert: Encodable {
        let id: UUID
        let userId: UUID
        let icon: String
        let name: String
        let targetAmountMinor: Int
        let currentAmountMinor: Int
        let targetDate: String
        let monthlyContributionMinor: Int
        let currency: String
    }

    private struct GoalHoldingLink: Encodable {
        let goalId: UUID
        let holdingId: UUID
    }
}
