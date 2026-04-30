import Foundation

struct LiveBillersRepository: BillersRepositorying {
    private let apiClient: APIClient

    init(apiClient: APIClient) {
        self.apiClient = apiClient
    }

    func savedBills() async throws -> [SavedBill] {
        try await apiClient.request(PaymentsEndpoint.savedBills)
    }

    func billers(in category: Biller.Category) async throws -> [Biller] {
        let all: [Biller] = try await apiClient.request(PaymentsEndpoint.billers(category: category))
        // Mock mode returns all billers; live mode sends category as query param so server filters.
        // Client-side filter ensures correctness in both modes.
        return all.filter { $0.category == category }
    }

    func fetchBill(billerID: UUID, consumerNumber: String) async throws -> BillFetchResult {
        try await apiClient.request(PaymentsEndpoint.fetchBill(billerID: billerID, consumerNumber: consumerNumber))
    }
}
