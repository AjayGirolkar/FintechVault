import Foundation
import OSLog

protocol LoadSpendingInsightsUseCasing: Sendable {
    func execute(now: Date) async throws -> SpendingInsights
}

/// Loads a 6-month window of transactions across every account, categorizes
/// them by merchant, and computes current-month per-category spend, the
/// 6-month total-spend trend, and month-over-month deltas. Debits only —
/// credits (income, refunds) never count toward spend.
struct LoadSpendingInsightsUseCase: LoadSpendingInsightsUseCasing {
    let transactionsRepository: any TransactionsRepositorying
    let accountsRepository: any AccountsRepositorying

    /// `TransactionsRepositorying` has no date-range query, so we fetch a
    /// generous page per account and filter in-memory.
    private let perAccountLimit = 500

    func execute(now: Date = Date()) async throws -> SpendingInsights {
        async let accountsTask = accountsRepository.fetchAccounts()
        let accounts = try await accountsTask

        guard !accounts.isEmpty else { return .empty }

        let transactions = try await withThrowingTaskGroup(of: [Transaction].self) { group in
            for account in accounts {
                group.addTask { [perAccountLimit] in
                    try await transactionsRepository.transactions(for: account.id, limit: perAccountLimit)
                }
            }
            var all: [Transaction] = []
            for try await chunk in group { all.append(contentsOf: chunk) }
            return all
        }

        return SpendingInsightsCalculator.compute(transactions: transactions, now: now)
    }
}

/// Pure aggregation kernel — no I/O. Factored out so the math is unit-tested
/// directly against in-memory fixtures without a repository.
enum SpendingInsightsCalculator {
    static func compute(
        transactions: [Transaction],
        now: Date,
        calendar: Calendar = .current,
        monthsBack: Int = 6
    ) -> SpendingInsights {
        let buckets = monthBuckets(endingAt: now, count: monthsBack, calendar: calendar)
        guard let currentBucket = buckets.last else { return .empty }
        let priorBucket = buckets.count >= 2 ? buckets[buckets.count - 2] : nil

        // 6-month total-spend trend (debits only), oldest → newest.
        let trend: [MonthlySpendPoint] = buckets.map { bucket in
            let total = debitTotal(in: transactions) { bucket.contains($0.date) }
            return MonthlySpendPoint(monthStart: bucket.start, total: Money(amount: total))
        }

        // Per-category spend for the current month (debits only).
        var currentByCategory: [SpendCategory: Decimal] = [:]
        var priorByCategory: [SpendCategory: Decimal] = [:]
        for txn in transactions where txn.direction == .debit {
            let category = MerchantCategorizer.category(for: txn.merchant)
            if currentBucket.contains(txn.date) {
                currentByCategory[category, default: 0] += txn.amount.amount
            } else if let priorBucket, priorBucket.contains(txn.date) {
                priorByCategory[category, default: 0] += txn.amount.amount
            }
        }

        let categories: [CategorySpend] = currentByCategory
            .map { category, total in
                let prior = priorByCategory[category] ?? 0
                let delta = total - prior
                let percent = prior == 0
                    ? 0
                    : (NSDecimalNumber(decimal: delta).doubleValue / NSDecimalNumber(decimal: prior).doubleValue) * 100.0
                return CategorySpend(
                    category: category,
                    total: Money(amount: total),
                    monthOverMonthDelta: Money(amount: delta),
                    monthOverMonthPercent: percent
                )
            }
            .sorted { $0.total.amount > $1.total.amount }

        let currentTotal = currentByCategory.values.reduce(Decimal(0), +)

        return SpendingInsights(
            categories: categories,
            monthlyTrend: trend,
            currentMonthTotal: Money(amount: currentTotal)
        )
    }

    // MARK: - Month bucketing

    /// Half-open calendar-month interval `[start, end)`.
    struct MonthBucket: Sendable {
        let start: Date
        let end: Date
        func contains(_ date: Date) -> Bool { date >= start && date < end }
    }

    /// `count` consecutive month buckets ending with the month containing
    /// `endingAt`, oldest → newest.
    static func monthBuckets(endingAt: Date, count: Int, calendar: Calendar) -> [MonthBucket] {
        guard count > 0,
              let currentStart = calendar.dateInterval(of: .month, for: endingAt)?.start
        else { return [] }

        var buckets: [MonthBucket] = []
        for offset in stride(from: count - 1, through: 0, by: -1) {
            guard let start = calendar.date(byAdding: .month, value: -offset, to: currentStart),
                  let end = calendar.date(byAdding: .month, value: 1, to: start)
            else { continue }
            buckets.append(MonthBucket(start: start, end: end))
        }
        return buckets
    }

    private static func debitTotal(in transactions: [Transaction], where predicate: (Transaction) -> Bool) -> Decimal {
        transactions
            .filter { $0.direction == .debit && predicate($0) }
            .reduce(Decimal(0)) { $0 + $1.amount.amount }
    }
}
