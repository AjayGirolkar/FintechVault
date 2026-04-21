import Foundation

actor MockGoalsRepository: GoalsRepositorying {
    private var goals: [FinancialGoal]

    init(goals: [FinancialGoal] = MockGoalsRepository.seed()) {
        self.goals = goals
    }

    func fetchAll() async throws -> [FinancialGoal] {
        try await Task.sleep(for: .milliseconds(200))
        return goals
    }

    func upsert(_ goal: FinancialGoal) async throws -> FinancialGoal {
        if let idx = goals.firstIndex(where: { $0.id == goal.id }) {
            goals[idx] = goal
        } else {
            goals.append(goal)
        }
        return goal
    }

    func delete(goalID: UUID) async throws {
        goals.removeAll { $0.id == goalID }
    }

    static func seed() -> [FinancialGoal] {
        let calendar = Calendar.current
        let now = Date()
        return [
            FinancialGoal(
                id: WealthFixtureIDs.goal1,
                icon: "house.fill",
                name: "Down Payment",
                targetAmount: Money(amount: 2000000),
                currentAmount: Money(amount: 1240000),
                targetDate: calendar.date(byAdding: .year, value: 3, to: now) ?? now,
                monthlyContribution: Money(amount: 25000),
                linkedHoldingIDs: [WealthFixtureIDs.ppfas, WealthFixtureIDs.hdfc]
            ),
            FinancialGoal(
                id: WealthFixtureIDs.goal2,
                icon: "airplane.departure",
                name: "Retirement",
                targetAmount: Money(amount: 10000000),
                currentAmount: Money(amount: 1800000),
                targetDate: calendar.date(byAdding: .year, value: 20, to: now) ?? now,
                monthlyContribution: Money(amount: 15000),
                linkedHoldingIDs: [WealthFixtureIDs.nps, WealthFixtureIDs.epf, WealthFixtureIDs.ppfas]
            ),
        ]
    }
}
