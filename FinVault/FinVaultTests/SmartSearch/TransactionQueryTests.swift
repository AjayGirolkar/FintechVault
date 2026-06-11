import Foundation
import Testing
@testable import FinVault

@Suite("TransactionQuery filtering")
struct TransactionQueryTests {
    private let rows = SmartSearchFixtures.mixed

    @Test func empty_query_matches_everything() {
        let query = TransactionQuery()
        #expect(query.apply(to: rows).count == rows.count)
    }

    @Test func category_filter_keeps_only_that_category() {
        var query = TransactionQuery()
        query.category = .dining
        let result = query.apply(to: rows)
        #expect(result.count == 1)
        #expect(result.first?.merchant == "Swiggy")
    }

    @Test func merchant_substring_filter_is_case_insensitive() {
        var query = TransactionQuery()
        query.merchant = "amaz"
        let result = query.apply(to: rows)
        #expect(result.count == 1)
        #expect(result.first?.merchant == "Amazon")
    }

    @Test func direction_filter_separates_credit_and_debit() {
        var credit = TransactionQuery(); credit.direction = .credit
        var debit = TransactionQuery(); debit.direction = .debit
        #expect(credit.apply(to: rows).count == 1)
        #expect(debit.apply(to: rows).count == 4)
    }

    @Test func min_amount_filter_uses_absolute_amount() {
        var query = TransactionQuery()
        query.minAmount = 1000
        let result = query.apply(to: rows)
        // Amazon 1200 + Salary 90000 qualify; 540/230/980 do not.
        #expect(result.count == 2)
    }

    @Test func date_range_filter_bounds_inclusively() {
        var query = TransactionQuery()
        query.fromDate = Calendar.current.date(byAdding: .day, value: -3, to: .now)
        let result = query.apply(to: rows)
        // daysAgo 0..3 → Swiggy(2), Uber(1), Salary(3); excludes Amazon(5), BigBasket(10).
        #expect(result.count == 3)
    }

    @Test func combined_filters_intersect() {
        var query = TransactionQuery()
        query.direction = .debit
        query.minAmount = 900
        let result = query.apply(to: rows)
        // Amazon 1200 + BigBasket 980 (both debits ≥ 900).
        #expect(result.count == 2)
    }
}
