import Foundation

struct FinAIContext: AIContextProviding {
    let snapshot: PortfolioSnapshot

    var systemPrompt: String {
        """
        You are FinAI, a personal finance assistant built into FinVault — an Indian fintech app.
        You help users understand their investment portfolio and make better financial decisions.
        Currency is Indian Rupees (₹). Keep answers concise and actionable.
        Never recommend specific securities or guarantee investment returns.
        Always remind users that FinVault is a tracking app — it does not execute trades.

        === CURRENT PORTFOLIO SNAPSHOT ===
        Net Worth: \(snapshot.netWorth.formatted())
        Today's Change: \(sign(snapshot.netWorthDelta))\(snapshot.netWorthDelta.formatted()) (\(pct(snapshot.netWorthDeltaPercent)))
        All-time P&L: \(sign(snapshot.allTimeDelta))\(snapshot.allTimeDelta.formatted()) (\(pct(snapshot.allTimeDeltaPercent)))

        Asset Allocation:
        \(allocationSummary)

        Active SIPs (\(snapshot.sips.filter { $0.isActive }.count) running):
        \(sipsSummary)

        Financial Goals (\(snapshot.goals.count) total):
        \(goalsSummary)
        === END SNAPSHOT ===
        """
    }

    var quickActions: [String] {
        [
            "How is my portfolio doing today?",
            "Which asset class is performing best?",
            "Am I on track with my goals?",
            "Should I increase my SIP amount?"
        ]
    }

    // MARK: - Private helpers

    private func sign(_ money: Money) -> String { money.amount >= 0 ? "+" : "" }
    private func pct(_ value: Double) -> String { String(format: "%.2f%%", value) }

    private var allocationSummary: String {
        let nonZero = snapshot.assetClasses.filter { $0.currentValue.amount > 0 }
        guard !nonZero.isEmpty else { return "• No holdings yet" }
        return nonZero.map { cls in
            "• \(cls.assetClass.displayName): \(cls.currentValue.formatted()) (\(String(format: "%.1f%%", cls.allocationPercent)))"
        }.joined(separator: "\n")
    }

    private var sipsSummary: String {
        let active = snapshot.sips.filter { $0.isActive }
        guard !active.isEmpty else { return "• No active SIPs" }
        return active.map { sip in
            "• \(sip.fundName): \(sip.monthlyAmount.formatted())/mo — \(sip.completedInstallments)/\(sip.totalInstallments) installments done"
        }.joined(separator: "\n")
    }

    private var goalsSummary: String {
        guard !snapshot.goals.isEmpty else { return "• No goals set" }
        return snapshot.goals.map { goal in
            let pctDone = Int(goal.progressFraction * 100)
            let overdue = goal.isOverdue ? " (OVERDUE)" : ""
            return "• \(goal.name): \(pctDone)% of \(goal.targetAmount.formatted())\(overdue)"
        }.joined(separator: "\n")
    }
}
