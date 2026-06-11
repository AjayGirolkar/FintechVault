import Foundation

/// Spend total for a single category in the current month, plus the
/// month-over-month delta versus the prior month (debits only).
struct CategorySpend: Identifiable, Hashable, Sendable {
    var id: SpendCategory { category }
    let category: SpendCategory
    let total: Money
    /// Signed change vs. the prior calendar month. Positive = spent more.
    let monthOverMonthDelta: Money
    /// Percent change vs. prior month, 0 when there was no prior spend.
    let monthOverMonthPercent: Double
}

/// One bucket of the 6-month total-spend trend (debits only).
struct MonthlySpendPoint: Identifiable, Hashable, Sendable {
    var id: Date { monthStart }
    /// First instant of the calendar month this bucket represents.
    let monthStart: Date
    let total: Money
}

/// Fully computed snapshot consumed by the Insights screen.
struct SpendingInsights: Hashable, Sendable {
    /// Current-month per-category spend, sorted high → low.
    let categories: [CategorySpend]
    /// Last 6 calendar months of total spend, oldest → newest.
    let monthlyTrend: [MonthlySpendPoint]
    /// Total debits for the current calendar month.
    let currentMonthTotal: Money

    var isEmpty: Bool { categories.isEmpty && currentMonthTotal.amount == 0 }

    static let empty = SpendingInsights(categories: [], monthlyTrend: [], currentMonthTotal: .zero)
}
