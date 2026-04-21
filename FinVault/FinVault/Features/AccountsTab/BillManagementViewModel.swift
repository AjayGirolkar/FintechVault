import Observation
import Foundation

@Observable
@MainActor
final class BillManagementViewModel {
    enum State: Equatable {
        case loading
        case loaded(bills: [SavedBill], mandates: [AutopayMandate])
        case error(VaultError)
    }

    private(set) var state: State = .loading
    private(set) var selectedCalendarDate: Date = Calendar.current.startOfDay(for: Date())

    var onSelectBill: ((UUID) -> Void)?
    var onAddBiller: (() -> Void)?

    private let billersRepository: any BillersRepositorying
    private let mandatesRepository: any MandatesRepositorying

    init(
        billersRepository: any BillersRepositorying,
        mandatesRepository: any MandatesRepositorying
    ) {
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
            state = .loaded(bills: resolvedBills, mandates: resolvedMandates)
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.validation(.unknown))
        }
    }

    func selectDate(_ date: Date) {
        selectedCalendarDate = Calendar.current.startOfDay(for: date)
    }

    func selectBill(_ id: UUID) { onSelectBill?(id) }
    func addBiller() { onAddBiller?() }

    func mandate(for billID: UUID, from mandates: [AutopayMandate]) -> AutopayMandate? {
        mandates.first { $0.billID == billID && $0.status == .active }
    }

    func billsDue(on date: Date, from bills: [SavedBill]) -> [SavedBill] {
        let cal = Calendar.current
        let day = cal.startOfDay(for: date)
        return bills.filter { cal.startOfDay(for: $0.dueDate) == day }
    }

    func datesWithDueBills(in bills: [SavedBill]) -> Set<Date> {
        let cal = Calendar.current
        return Set(bills.map { cal.startOfDay(for: $0.dueDate) })
    }
}
