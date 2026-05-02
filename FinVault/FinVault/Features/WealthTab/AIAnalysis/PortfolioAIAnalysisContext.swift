import Foundation

struct PortfolioAIAnalysisContext: AIContextProviding {
    let snapshot: PortfolioSnapshot

    var systemPrompt: String {
        """
        You are FinAI, an AI assistant inside FinVault (an Indian fintech tracking app).
        Task: Produce a personalized portfolio analysis and recommended next actions based on the snapshot below.

        Important:
        - Do NOT recommend specific securities, tickers, funds, or individual stocks.
        - Do NOT guarantee returns.
        - Keep it educational and framed as "consider" / "options" rather than directives.
        - Always include a disclaimer: "Not financial advice. FinVault is a tracking app and does not execute trades."
        - Currency is Indian Rupees (₹).

        Output format (use markdown):
        1) **Snapshot summary** (2–3 bullets)
        2) **What to do next (top 3 actions)** (short, actionable checklist)
        3) **Risks & gaps** (3–6 bullets)
        4) **Rebalancing ideas** (no specific securities; talk in asset classes and percentages)
        5) **Goals & SIPs** (tie actions to goals and SIP cadence)
        6) **Disclaimers** (1–2 lines)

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

    var quickActions: [String] { ["Generate analysis"] }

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

