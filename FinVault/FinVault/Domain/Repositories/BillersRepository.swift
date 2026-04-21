import Foundation

protocol BillersRepositorying: Sendable {
    func savedBills() async throws -> [SavedBill]
    func billers(in category: Biller.Category) async throws -> [Biller]
    func fetchBill(billerID: UUID, consumerNumber: String) async throws -> BillFetchResult
}
