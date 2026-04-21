import Observation
import Foundation

@Observable
@MainActor
final class SavedBillDetailViewModel {
    enum State: Equatable {
        case loading
        case loaded(bill: SavedBill, mandate: AutopayMandate?)
        case error(VaultError)
    }

    private(set) var state: State = .loading

    var onPayNow: ((UUID) -> Void)?
    var onCreateAutopay: ((UUID, String, String) -> Void)?
    var onRevokeAutopay: (() -> Void)?

    private let billID: UUID
    private let billersRepository: any BillersRepositorying
    private let mandatesRepository: any MandatesRepositorying

    init(
        billID: UUID,
        billersRepository: any BillersRepositorying,
        mandatesRepository: any MandatesRepositorying
    ) {
        self.billID = billID
        self.billersRepository = billersRepository
        self.mandatesRepository = mandatesRepository
    }

    func onAppear() async {
        if case .loaded = state { return }
        await reload()
    }

    func reload() async {
        state = .loading
        do {
            async let bills = billersRepository.savedBills()
            async let mandates = mandatesRepository.fetchAll()
            let (resolvedBills, resolvedMandates) = try await (bills, mandates)

            guard let bill = resolvedBills.first(where: { $0.id == billID }) else {
                state = .error(.validation(.unknown))
                return
            }
            let mandate = resolvedMandates.first { $0.billID == billID && $0.status == .active }
            state = .loaded(bill: bill, mandate: mandate)
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.validation(.unknown))
        }
    }

    func tapPayNow() { onPayNow?(billID) }

    func tapCreateAutopay() {
        if case .loaded(let bill, _) = state {
            let icon = iconFor(billerName: bill.nickname ?? bill.billerName)
            onCreateAutopay?(bill.id, bill.billerName, icon)
        }
    }

    func tapRevokeAutopay() { onRevokeAutopay?() }

    private func iconFor(billerName: String) -> String {
        let name = billerName.lowercased()
        if name.contains("electric") || name.contains("bescom") { return "bolt.fill" }
        if name.contains("water") { return "drop.fill" }
        if name.contains("mobile") || name.contains("airtel") { return "antenna.radiowaves.left.and.right" }
        return "doc.text.fill"
    }
}
