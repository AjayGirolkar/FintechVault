import Foundation

protocol BillersRepositorying: Sendable {
    func savedBills() async throws -> [SavedBill]
}

