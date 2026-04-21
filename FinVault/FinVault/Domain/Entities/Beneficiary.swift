import Foundation

struct Beneficiary: Identifiable, Sendable, Equatable {
    let id: UUID
    let displayName: String
    let vpa: String?
    var isFavourite: Bool = false
    var bankName: String? = nil
    var accountNumberSuffix: String? = nil
    var ifsc: String? = nil
}

