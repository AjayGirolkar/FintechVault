import Foundation

struct Account: Identifiable, Hashable, Codable, Sendable {
    enum Kind: String, Codable, Sendable {
        case checking
        case savings
        case investment
    }

    let id: UUID
    let kind: Kind
    let displayName: String
    let accountNumberSuffix: String
    let balance: Money
}
