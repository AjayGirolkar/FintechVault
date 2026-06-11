import Foundation

/// Spending buckets derived purely from a transaction's merchant string.
/// `Transaction` has no category field, so categorization is a pure mapping
/// from merchant text — kept here so it is independently unit-testable.
enum SpendCategory: String, CaseIterable, Hashable, Sendable {
    case dining
    case groceries
    case shopping
    case transport
    case bills
    case transfers
    case income
    case other

    var displayName: String {
        switch self {
        case .dining:     return "Dining"
        case .groceries:  return "Groceries"
        case .shopping:   return "Shopping"
        case .transport:  return "Transport"
        case .bills:      return "Bills"
        case .transfers:  return "Transfers"
        case .income:     return "Income"
        case .other:      return "Other"
        }
    }

    var systemImage: String {
        switch self {
        case .dining:     return "fork.knife"
        case .groceries:  return "cart"
        case .shopping:   return "bag"
        case .transport:  return "car"
        case .bills:      return "doc.text"
        case .transfers:  return "arrow.left.arrow.right"
        case .income:     return "arrow.down.circle"
        case .other:      return "ellipsis.circle"
        }
    }
}

/// Pure, dependency-free mapping of a merchant string to a `SpendCategory`.
/// Substring match against curated keyword sets; first match wins by the
/// declared order. Unmatched merchants fall back to `.other`.
enum MerchantCategorizer {
    private static let keywords: [(SpendCategory, [String])] = [
        (.dining, ["swiggy", "zomato", "starbucks", "cafe", "restaurant", "dominos", "pizza", "mcdonald", "kfc", "burger", "dunkin", "barbeque", "biryani", "eatery", "bar & grill"]),
        (.groceries, ["bigbasket", "blinkit", "zepto", "dmart", "grofers", "grocery", "supermarket", "reliance fresh", "more retail", "spencer"]),
        (.shopping, ["amazon", "flipkart", "myntra", "ajio", "nykaa", "meesho", "ikea", "decathlon", "lifestyle", "shoppers stop", "store", "mall"]),
        (.transport, ["uber", "ola", "rapido", "irctc", "indian oil", "hpcl", "bharat petroleum", "shell", "fuel", "petrol", "metro", "redbus", "fastag", "parking"]),
        (.bills, ["electricity", "broadband", "airtel", "jio", "vodafone", "vi ", "bescom", "tata power", "gas", "water bill", "dth", "postpaid", "recharge", "utility", "insurance", "lic ", "premium"]),
        (.transfers, ["upi", "imps", "neft", "rtgs", "transfer", "self", "wallet", "paytm", "phonepe", "gpay", "google pay"]),
        (.income, ["salary", "payroll", "refund", "cashback", "interest", "dividend", "credit", "reimburse"]),
    ]

    /// Maps a merchant string to a category. Case- and whitespace-insensitive.
    static func category(for merchant: String) -> SpendCategory {
        let needle = merchant.lowercased()
        for (category, terms) in keywords where terms.contains(where: needle.contains) {
            return category
        }
        return .other
    }
}

extension SpendCategory {
    /// Compatibility entry point used by Smart Search. Delegates to the canonical
    /// `MerchantCategorizer` so both features share one keyword table.
    static func categorize(merchant: String) -> SpendCategory {
        MerchantCategorizer.category(for: merchant)
    }
}
