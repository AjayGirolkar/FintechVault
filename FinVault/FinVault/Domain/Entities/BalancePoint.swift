import Foundation

struct BalancePoint: Hashable, Sendable {
    let date: Date
    let balance: Money
}
