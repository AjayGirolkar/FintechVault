import Foundation

struct Money: Hashable, Codable, Sendable {
    let amount: Decimal
    let currencyCode: String

    init(amount: Decimal, currencyCode: String = "INR") {
        self.amount = amount
        self.currencyCode = currencyCode
    }

    static let zero = Money(amount: 0)

    func formatted(locale: Locale = .current) -> String {
        amount.formatted(.currency(code: currencyCode).locale(locale))
    }

    var isPositive: Bool { amount > 0 }
    var isNegative: Bool { amount < 0 }
}

extension Money: Comparable {
    static func < (lhs: Money, rhs: Money) -> Bool { lhs.amount < rhs.amount }
}

extension Money {
    static func + (lhs: Money, rhs: Money) -> Money {
        precondition(lhs.currencyCode == rhs.currencyCode, "Cannot add mixed currencies")
        return Money(amount: lhs.amount + rhs.amount, currencyCode: lhs.currencyCode)
    }

    static func - (lhs: Money, rhs: Money) -> Money {
        precondition(lhs.currencyCode == rhs.currencyCode, "Cannot subtract mixed currencies")
        return Money(amount: lhs.amount - rhs.amount, currencyCode: lhs.currencyCode)
    }
}
