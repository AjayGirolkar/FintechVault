import Foundation

struct Transaction: Identifiable, Hashable, Codable, Sendable {
    enum Direction: String, Codable, Sendable {
        case credit
        case debit
    }

    let id: UUID
    let accountID: UUID
    let date: Date
    let merchant: String
    let memo: String?
    let amount: Money
    let direction: Direction
}
