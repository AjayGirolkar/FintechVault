import Foundation
import Testing
@testable import FinVault

@Suite("Money")
struct MoneyTests {
    @Test func zero_has_amount_zero() {
        #expect(Money.zero.amount == 0)
        #expect(Money.zero.currencyCode == "USD")
    }

    @Test func addition_of_same_currency_sums_amounts() {
        let sum = Money(amount: 10) + Money(amount: 5)
        #expect(sum.amount == 15)
    }

    @Test func subtraction_of_same_currency_differences_amounts() {
        let diff = Money(amount: 10) - Money(amount: 5)
        #expect(diff.amount == 5)
    }

    @Test func isPositive_detects_positive_amount() {
        #expect(Money(amount: 1).isPositive)
        #expect(!Money(amount: -1).isPositive)
        #expect(!Money.zero.isPositive)
    }

    @Test func isNegative_detects_negative_amount() {
        #expect(Money(amount: -1).isNegative)
        #expect(!Money(amount: 1).isNegative)
    }

    @Test func formatted_uses_currency_code() {
        let formatted = Money(amount: 1234.56, currencyCode: "USD").formatted(locale: Locale(identifier: "en_US"))
        #expect(formatted.contains("1,234.56"))
    }
}
