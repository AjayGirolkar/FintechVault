import Foundation

/// Assembles the portfolio snapshot from live Supabase reads.
///
/// Asset-class summaries, SIPs and goals are aggregated from the `holdings`, `sips` and
/// `financial_goals` repos (mirrors `MockPortfolioRepository`, reusing their enum/date mapping
/// rather than re-deriving it here). `netWorthHistory` is read from `portfolio_snapshots`.
///
/// Note: `portfolio_snapshots` and `holding_price_history` are populated by a scheduled
/// aggregate job / Edge Function (S8), not seeded yet — so `netWorthHistory` and per-class
/// sparklines are empty until that lands. See `BACKEND_TODO.md` § Data layer migration.
struct LivePortfolioRepository: PortfolioRepositorying {
    private let holdings: any HoldingsRepositorying
    private let sips: any SIPsRepositorying
    private let goals: any GoalsRepositorying
    private let rest: SupabaseREST

    init(
        holdings: any HoldingsRepositorying,
        sips: any SIPsRepositorying,
        goals: any GoalsRepositorying,
        rest: SupabaseREST
    ) {
        self.holdings = holdings
        self.sips = sips
        self.goals = goals
        self.rest = rest
    }

    private struct SnapshotRow: Decodable {
        let asOfDate: String  // bare `date` column — parsed via DateOnly
        let netWorthMinor: Int
    }

    func fetchSnapshot() async throws -> PortfolioSnapshot {
        async let sipsTask = sips.fetchAll()
        async let goalsTask = goals.fetchAll()
        async let historyTask = netWorthHistory()
        let summaries = try await assetClassSummaries()
        let sipList = try await sipsTask
        let goalList = try await goalsTask
        let history = try await historyTask

        let totalCurrent = summaries.reduce(Decimal(0)) { $0 + $1.currentValue.amount }
        let totalInvested = summaries.reduce(Decimal(0)) { $0 + $1.investedValue.amount }
        let dayDeltaTotal = summaries.reduce(Decimal(0)) { $0 + $1.dayDelta.amount }
        let allTimeDelta = totalCurrent - totalInvested

        let allocated = summaries.map { summary -> AssetClassSummary in
            var copy = summary
            copy.allocationPercent = totalCurrent > 0
                ? NSDecimalNumber(decimal: summary.currentValue.amount).doubleValue /
                  NSDecimalNumber(decimal: totalCurrent).doubleValue * 100
                : 0
            return copy
        }

        let previous = totalCurrent - dayDeltaTotal
        let dayDeltaPercent = previous > 0
            ? NSDecimalNumber(decimal: dayDeltaTotal).doubleValue /
              NSDecimalNumber(decimal: previous).doubleValue * 100
            : 0
        let allTimePercent = totalInvested > 0
            ? NSDecimalNumber(decimal: allTimeDelta).doubleValue /
              NSDecimalNumber(decimal: totalInvested).doubleValue * 100
            : 0

        return PortfolioSnapshot(
            netWorth: Money(amount: totalCurrent),
            netWorthDelta: Money(amount: dayDeltaTotal),
            netWorthDeltaPercent: dayDeltaPercent,
            allTimeDelta: Money(amount: allTimeDelta),
            allTimeDeltaPercent: allTimePercent,
            netWorthHistory: history,
            assetClasses: allocated,
            sips: sipList,
            goals: goalList
        )
    }

    private func assetClassSummaries() async throws -> [AssetClassSummary] {
        let repo = holdings
        var byClass: [AssetClass: [Holding]] = [:]
        try await withThrowingTaskGroup(of: (AssetClass, [Holding]).self) { group in
            for cls in AssetClass.allCases {
                group.addTask { (cls, try await repo.fetchHoldings(for: cls)) }
            }
            for try await (cls, clsHoldings) in group {
                byClass[cls] = clsHoldings
            }
        }
        return AssetClass.allCases.map { Self.summary(for: $0, holdings: byClass[$0] ?? []) }
    }

    private static func summary(for cls: AssetClass, holdings: [Holding]) -> AssetClassSummary {
        let current = holdings.reduce(Decimal(0)) { $0 + $1.currentValue.amount }
        let invested = holdings.reduce(Decimal(0)) { $0 + $1.investedValue.amount }
        let dayDelta = holdings.reduce(Decimal(0)) { $0 + $1.dayDelta.amount }
        let currentD = NSDecimalNumber(decimal: current).doubleValue
        let investedD = NSDecimalNumber(decimal: invested).doubleValue
        let prevD = currentD - NSDecimalNumber(decimal: dayDelta).doubleValue
        let dayPct = prevD > 0 ? (currentD - prevD) / prevD * 100 : 0
        let allTimePct = investedD > 0 ? (currentD - investedD) / investedD * 100 : 0
        return AssetClassSummary(
            id: UUID(),
            assetClass: cls,
            currentValue: Money(amount: current),
            investedValue: Money(amount: invested),
            dayDelta: Money(amount: dayDelta),
            dayDeltaPercent: dayPct,
            allTimeDeltaPercent: allTimePct,
            sparkline: [],
            allocationPercent: 0
        )
    }

    private func netWorthHistory() async throws -> [PricePoint] {
        let rows: [SnapshotRow] = try await rest.select(
            from: "portfolio_snapshots",
            query: [("select", "as_of_date,net_worth_minor"), ("order", "as_of_date.asc")]
        )
        return rows.compactMap { row in
            guard let date = DateOnly.parse(row.asOfDate) else { return nil }
            return PricePoint(
                date: date,
                price: NSDecimalNumber(decimal: Decimal(row.netWorthMinor) / 100).doubleValue
            )
        }
    }
}
