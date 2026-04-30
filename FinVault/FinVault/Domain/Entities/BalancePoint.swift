import Foundation

struct BalancePoint: Hashable, Codable, Sendable {
    let date: Date
    let balance: Money
}
