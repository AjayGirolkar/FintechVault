import Foundation

final class MockPortfolioRepository: PortfolioRepositorying, @unchecked Sendable {

    func fetchSnapshot() async throws -> PortfolioSnapshot {
        try await Task.sleep(for: .milliseconds(400))
        return Self.seed()
    }

    static func seed() -> PortfolioSnapshot {
        let sips = MockSIPsRepository.seed()
        let goals = MockGoalsRepository.seed()
        let classes = assetClassSummaries()
        let totalCurrent = classes.reduce(Decimal(0)) { $0 + $1.currentValue.amount }
        let totalInvested = classes.reduce(Decimal(0)) { $0 + $1.investedValue.amount }
        let dayDeltaTotal = classes.reduce(Decimal(0)) { $0 + $1.dayDelta.amount }
        let allTimeDelta = totalCurrent - totalInvested

        let updatedClasses = classes.map { summary in
            var s = summary
            let pct = totalCurrent > 0
                ? NSDecimalNumber(decimal: summary.currentValue.amount).doubleValue /
                  NSDecimalNumber(decimal: totalCurrent).doubleValue * 100
                : 0
            return AssetClassSummary(
                id: s.id, assetClass: s.assetClass,
                currentValue: s.currentValue, investedValue: s.investedValue,
                dayDelta: s.dayDelta, dayDeltaPercent: s.dayDeltaPercent,
                allTimeDeltaPercent: s.allTimeDeltaPercent,
                sparkline: s.sparkline, allocationPercent: pct
            )
        }

        let dayDeltaPercent = totalCurrent > 0
            ? NSDecimalNumber(decimal: dayDeltaTotal).doubleValue /
              NSDecimalNumber(decimal: totalCurrent - dayDeltaTotal).doubleValue * 100
            : 0
        let allTimePct = totalInvested > 0
            ? NSDecimalNumber(decimal: allTimeDelta).doubleValue /
              NSDecimalNumber(decimal: totalInvested).doubleValue * 100
            : 0

        return PortfolioSnapshot(
            netWorth: Money(amount: totalCurrent),
            netWorthDelta: Money(amount: dayDeltaTotal),
            netWorthDeltaPercent: dayDeltaPercent,
            allTimeDelta: Money(amount: allTimeDelta),
            allTimeDeltaPercent: allTimePct,
            netWorthHistory: netWorthHistory(baseValue: NSDecimalNumber(decimal: totalCurrent).doubleValue),
            assetClasses: updatedClasses,
            sips: sips,
            goals: goals
        )
    }

    private static func assetClassSummaries() -> [AssetClassSummary] {
        let holdings = MockHoldingsRepository.allHoldings()
        return AssetClass.allCases.map { cls in
            let clsHoldings = holdings.filter { $0.assetClass == cls }
            let current = clsHoldings.reduce(Decimal(0)) { $0 + $1.currentValue.amount }
            let invested = clsHoldings.reduce(Decimal(0)) { $0 + $1.investedValue.amount }
            let dayDelta = clsHoldings.reduce(Decimal(0)) { $0 + $1.dayDelta.amount }
            let currentD = NSDecimalNumber(decimal: current).doubleValue
            let prevD = currentD - NSDecimalNumber(decimal: dayDelta).doubleValue
            let dayPct = prevD > 0 ? (currentD - prevD) / prevD * 100 : 0
            let investedD = NSDecimalNumber(decimal: invested).doubleValue
            let allTimePct = investedD > 0 ? (currentD - investedD) / investedD * 100 : 0
            let sparkline = mockSparkline(base: currentD, points: 30)
            return AssetClassSummary(
                id: UUID(),
                assetClass: cls,
                currentValue: Money(amount: current),
                investedValue: Money(amount: invested),
                dayDelta: Money(amount: dayDelta),
                dayDeltaPercent: dayPct,
                allTimeDeltaPercent: allTimePct,
                sparkline: sparkline,
                allocationPercent: 0
            )
        }
    }

    static func netWorthHistory(baseValue: Double, days: Int = 90) -> [PricePoint] {
        priceHistory(base: baseValue * 0.88, current: baseValue, days: days)
    }

    static func priceHistory(base: Double, current: Double, days: Int) -> [PricePoint] {
        let calendar = Calendar.current
        let now = Date()
        var points: [PricePoint] = []
        let step = (current - base) / Double(days)
        let offsets: [Double] = [0.0, 0.3, -0.2, 0.5, 0.1, -0.1, 0.4, 0.2, -0.3, 0.6]
        for i in 0..<days {
            let date = calendar.date(byAdding: .day, value: -(days - 1 - i), to: now) ?? now
            let noise = offsets[i % offsets.count] * base * 0.005
            let price = base + step * Double(i) + noise
            points.append(PricePoint(date: date, price: max(price, 1)))
        }
        if !points.isEmpty {
            points[points.count - 1] = PricePoint(date: now, price: current)
        }
        return points
    }

    private static func mockSparkline(base: Double, points: Int) -> [Double] {
        let offsets = [0.0, 0.8, -0.5, 1.2, 0.3, -0.2, 1.0, 0.5, -0.3, 1.4, 0.2, -0.1,
                       0.9, 0.4, -0.2, 1.1, 0.6, -0.4, 1.3, 0.1, -0.1, 0.7, 0.5, 1.2,
                       -0.3, 0.8, 0.2, -0.1, 0.9, 1.0]
        return (0..<min(points, offsets.count)).map { i in
            max(base * (1 + offsets[i] * 0.01), 1)
        }
    }
}
