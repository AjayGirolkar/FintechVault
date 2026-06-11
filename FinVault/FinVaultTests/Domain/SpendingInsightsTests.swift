import Foundation
import Testing
@testable import FinVault

// MARK: - Test doubles

private struct StubAccountsRepository: AccountsRepositorying {
    let accounts: [Account]
    func fetchAccounts() async throws -> [Account] { accounts }
    func balanceHistory(for accountID: UUID, days: Int) async throws -> [BalancePoint] { [] }
    func netWorthHistory(days: Int) async throws -> [BalancePoint] { [] }
    func applyTransfer(from sourceID: UUID, to destinationID: UUID, amount: Money) async throws {}
}

private struct StubTransactionsRepository: TransactionsRepositorying {
    let byAccount: [UUID: [Transaction]]
    func transactions(for accountID: UUID, limit: Int) async throws -> [Transaction] {
        Array((byAccount[accountID] ?? []).prefix(limit))
    }
    func append(_ transaction: Transaction) async throws {}
}

// MARK: - Fixtures

private let cal = Calendar(identifier: .gregorian)

private func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
    var c = DateComponents()
    c.year = y; c.month = m; c.day = d; c.hour = 12
    return cal.date(from: c)!
}

private func txn(
    _ merchant: String,
    _ amount: Decimal,
    _ date: Date,
    _ direction: Transaction.Direction = .debit,
    account: UUID = UUID()
) -> Transaction {
    Transaction(
        id: UUID(),
        accountID: account,
        date: date,
        merchant: merchant,
        memo: nil,
        amount: Money(amount: amount),
        direction: direction
    )
}

// MARK: - Categorizer

@Suite("MerchantCategorizer")
struct MerchantCategorizerTests {
    @Test func maps_known_dining_merchants() {
        #expect(MerchantCategorizer.category(for: "Swiggy") == .dining)
        #expect(MerchantCategorizer.category(for: "ZOMATO order") == .dining)
        #expect(MerchantCategorizer.category(for: "Starbucks Coffee") == .dining)
    }

    @Test func maps_groceries_shopping_transport_bills() {
        #expect(MerchantCategorizer.category(for: "BigBasket") == .groceries)
        #expect(MerchantCategorizer.category(for: "Amazon.in") == .shopping)
        #expect(MerchantCategorizer.category(for: "Uber trip") == .transport)
        #expect(MerchantCategorizer.category(for: "Airtel postpaid bill") == .bills)
    }

    @Test func maps_transfers_and_income() {
        #expect(MerchantCategorizer.category(for: "UPI/PhonePe") == .transfers)
        #expect(MerchantCategorizer.category(for: "Monthly SALARY credit") == .income)
    }

    @Test func is_case_insensitive() {
        #expect(MerchantCategorizer.category(for: "uBeR") == .transport)
    }

    @Test func unknown_merchant_falls_back_to_other() {
        #expect(MerchantCategorizer.category(for: "Quantum Widgets LLP") == .other)
    }
}

// MARK: - Calculator: debits-only & per-category totals

@Suite("SpendingInsightsCalculator")
struct SpendingInsightsCalculatorTests {
    private let now = day(2026, 6, 15)

    @Test func per_category_totals_ignore_credits() {
        let txns = [
            txn("Swiggy", 300, day(2026, 6, 2)),                 // dining debit
            txn("Swiggy", 200, day(2026, 6, 5)),                 // dining debit
            txn("Salary", 50_000, day(2026, 6, 1), .credit),     // credit -> ignored
            txn("Amazon", 1_000, day(2026, 6, 7)),               // shopping debit
            txn("Refund Amazon", 400, day(2026, 6, 8), .credit), // credit -> ignored
        ]
        let result = SpendingInsightsCalculator.compute(transactions: txns, now: now, calendar: cal)

        let dining = result.categories.first { $0.category == .dining }
        let shopping = result.categories.first { $0.category == .shopping }
        #expect(dining?.total.amount == 500)
        #expect(shopping?.total.amount == 1_000)
        // No income/credit category leaks into the spend breakdown.
        #expect(!result.categories.contains { $0.category == .income })
        #expect(result.currentMonthTotal.amount == 1_500)
    }

    @Test func categories_sorted_high_to_low() {
        let txns = [
            txn("Swiggy", 200, day(2026, 6, 2)),
            txn("Amazon", 5_000, day(2026, 6, 3)),
            txn("Uber", 800, day(2026, 6, 4)),
        ]
        let result = SpendingInsightsCalculator.compute(transactions: txns, now: now, calendar: cal)
        #expect(result.categories.map(\.category) == [.shopping, .transport, .dining])
    }

    @Test func month_over_month_delta_and_percent() {
        let txns = [
            txn("Swiggy", 1_000, day(2026, 5, 10)), // prior month dining
            txn("Swiggy", 1_500, day(2026, 6, 10)), // current month dining
        ]
        let result = SpendingInsightsCalculator.compute(transactions: txns, now: now, calendar: cal)
        let dining = result.categories.first { $0.category == .dining }
        #expect(dining?.monthOverMonthDelta.amount == 500)        // 1500 - 1000
        #expect(abs((dining?.monthOverMonthPercent ?? 0) - 50.0) < 0.0001) // +50%
    }

    @Test func month_over_month_percent_zero_when_no_prior_spend() {
        let txns = [txn("Swiggy", 1_500, day(2026, 6, 10))]
        let result = SpendingInsightsCalculator.compute(transactions: txns, now: now, calendar: cal)
        let dining = result.categories.first { $0.category == .dining }
        #expect(dining?.monthOverMonthDelta.amount == 1_500)
        #expect(dining?.monthOverMonthPercent == 0)
    }

    @Test func prior_month_spend_excluded_from_current_totals() {
        let txns = [
            txn("Amazon", 999, day(2026, 5, 28)), // prior month, must not count current
            txn("Amazon", 100, day(2026, 6, 1)),
        ]
        let result = SpendingInsightsCalculator.compute(transactions: txns, now: now, calendar: cal)
        #expect(result.currentMonthTotal.amount == 100)
    }
}

// MARK: - Calculator: 6-month bucketing boundaries

@Suite("SpendingInsightsCalculator.trend")
struct SpendingTrendTests {
    private let now = day(2026, 6, 15)

    @Test func trend_has_six_buckets_oldest_to_newest() {
        let result = SpendingInsightsCalculator.compute(transactions: [], now: now, calendar: cal)
        #expect(result.monthlyTrend.count == 6)
        let starts = result.monthlyTrend.map { cal.component(.month, from: $0.monthStart) }
        #expect(starts == [1, 2, 3, 4, 5, 6]) // Jan…Jun 2026
    }

    @Test func transactions_bucket_into_their_calendar_month() {
        let txns = [
            txn("Amazon", 100, day(2026, 1, 5)),
            txn("Amazon", 200, day(2026, 3, 20)),
            txn("Amazon", 300, day(2026, 6, 1)),
        ]
        let result = SpendingInsightsCalculator.compute(transactions: txns, now: now, calendar: cal)
        let totals = result.monthlyTrend.map(\.total.amount)
        #expect(totals == [100, 0, 200, 0, 0, 300])
    }

    @Test func first_instant_of_month_is_included_last_is_excluded() {
        // Half-open [start, end): 1 June 00:00 in-window; 1 July 00:00 out.
        let juneStart = cal.dateInterval(of: .month, for: now)!.start
        let julyStart = cal.date(byAdding: .month, value: 1, to: juneStart)!
        let txns = [
            txn("Amazon", 10, juneStart),                          // included in June
            txn("Amazon", 99, julyStart.addingTimeInterval(-1)),   // 30 Jun 23:59:59 included
            txn("Amazon", 77, julyStart),                          // 1 Jul 00:00 excluded (out of window)
        ]
        let result = SpendingInsightsCalculator.compute(transactions: txns, now: now, calendar: cal)
        #expect(result.currentMonthTotal.amount == 109) // 10 + 99, not 77
    }

    @Test func older_than_window_is_dropped() {
        let txns = [
            txn("Amazon", 500, day(2025, 12, 31)), // Dec 2025, before Jan 2026 window start
            txn("Amazon", 50, day(2026, 6, 2)),
        ]
        let result = SpendingInsightsCalculator.compute(transactions: txns, now: now, calendar: cal)
        let sum = result.monthlyTrend.reduce(Decimal(0)) { $0 + $1.total.amount }
        #expect(sum == 50)
    }
}

// MARK: - Use case fan-out

@Suite("LoadSpendingInsightsUseCase")
struct LoadSpendingInsightsUseCaseTests {
    @Test func aggregates_across_all_accounts() async throws {
        let a1 = UUID(); let a2 = UUID()
        let accounts = [
            Account(id: a1, kind: .checking, displayName: "A1", accountNumberSuffix: "11", balance: .zero),
            Account(id: a2, kind: .savings, displayName: "A2", accountNumberSuffix: "22", balance: .zero),
        ]
        let now = day(2026, 6, 15)
        let txnsRepo = StubTransactionsRepository(byAccount: [
            a1: [txn("Swiggy", 200, day(2026, 6, 3), account: a1)],
            a2: [txn("Amazon", 800, day(2026, 6, 4), account: a2)],
        ])
        let sut = LoadSpendingInsightsUseCase(
            transactionsRepository: txnsRepo,
            accountsRepository: StubAccountsRepository(accounts: accounts)
        )
        let result = try await sut.execute(now: now)
        #expect(result.currentMonthTotal.amount == 1_000)
        #expect(result.categories.count == 2)
    }

    @Test func empty_when_no_accounts() async throws {
        let sut = LoadSpendingInsightsUseCase(
            transactionsRepository: StubTransactionsRepository(byAccount: [:]),
            accountsRepository: StubAccountsRepository(accounts: [])
        )
        let result = try await sut.execute(now: Date())
        #expect(result.isEmpty)
    }
}
