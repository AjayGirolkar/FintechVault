import Foundation

/// A structured filter over transactions. Claude fills these fields via tool-use;
/// `apply(to:)` runs them in-memory (the repo has no date-range/cursor API).
/// Every field is optional — a nil field means "don't constrain on this".
struct TransactionQuery: Equatable, Sendable {
    var category: SpendCategory?
    var merchant: String?
    var direction: Transaction.Direction?
    var fromDate: Date?
    var toDate: Date?
    var minAmount: Decimal?

    /// Pure, order-preserving filter. No sorting/limiting here — callers decide
    /// presentation. Amount comparison uses the transaction's absolute value so a
    /// debit of ₹500 matches `minAmount: 500` regardless of sign convention.
    func apply(to transactions: [Transaction]) -> [Transaction] {
        transactions.filter { matches($0) }
    }

    func matches(_ transaction: Transaction) -> Bool {
        if let category, SpendCategory.categorize(merchant: transaction.merchant) != category {
            return false
        }
        if let merchant, !merchant.isEmpty,
           !transaction.merchant.lowercased().contains(merchant.lowercased()) {
            return false
        }
        if let direction, transaction.direction != direction {
            return false
        }
        if let fromDate, transaction.date < fromDate {
            return false
        }
        if let toDate, transaction.date > toDate {
            return false
        }
        if let minAmount, abs(transaction.amount.amount) < minAmount {
            return false
        }
        return true
    }
}
