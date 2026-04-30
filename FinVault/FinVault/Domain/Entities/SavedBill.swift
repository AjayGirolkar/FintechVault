import Foundation

struct SavedBill: Identifiable, Codable, Sendable, Equatable {
    let id: UUID
    let billerName: String
    let nickname: String?
    let dueDate: Date
    let amountDue: Money
}

