import Observation

@Observable
@MainActor
final class TransactionsTabViewModel {
    enum State {
        case loading
        case loaded(recentReceipts: [PaymentReceipt], recentPayees: [Beneficiary], savedBills: [SavedBill])
        case error(VaultError)
    }

    private(set) var state: State = .loading

    private let loadHistory: any LoadTransactionHistoryUseCasing
    private let beneficiariesRepository: any BeneficiariesRepositorying
    private let billersRepository: any BillersRepositorying
    private let onNavigate: (TransactionsTabAction) -> Void

    init(
        loadHistory: any LoadTransactionHistoryUseCasing,
        beneficiariesRepository: any BeneficiariesRepositorying,
        billersRepository: any BillersRepositorying,
        onNavigate: @escaping (TransactionsTabAction) -> Void
    ) {
        self.loadHistory = loadHistory
        self.beneficiariesRepository = beneficiariesRepository
        self.billersRepository = billersRepository
        self.onNavigate = onNavigate
    }

    func onAppear() async {
        state = .loading
        do {
            async let receipts = loadHistory.execute(filter: PaymentsFilter(startDate: nil, endDate: nil, kinds: nil, accountSuffix: nil))
            async let payees = beneficiariesRepository.recentPayees(limit: 5)
            async let bills = billersRepository.savedBills()

            let (r, p, b) = try await (receipts, payees, bills)
            state = .loaded(recentReceipts: Array(r.prefix(5)), recentPayees: p, savedBills: b)
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.validation(.unknown))
        }
    }

    func heroAction(_ action: HeroAction) { onNavigate(.hero(action)) }
    func categoryTapped(_ category: CategoryItem) { onNavigate(.category(category)) }
    func recentPayeeTapped(_ payee: Beneficiary) { onNavigate(.recentPayee(payee)) }
    func receiptTapped(_ receipt: PaymentReceipt) { onNavigate(.receiptDetail(receipt)) }
    func seeAllHistoryTapped() { onNavigate(.seeAllHistory) }

    enum HeroAction { case scan, upi, bank, contact }

    enum CategoryItem {
        case bills, recharge, travel, request
        var title: String {
            switch self {
            case .bills:    return "Bills"
            case .recharge: return "Recharge"
            case .travel:   return "Travel"
            case .request:  return "Request"
            }
        }
        var icon: String {
            switch self {
            case .bills:    return "doc.text.fill"
            case .recharge: return "bolt.fill"
            case .travel:   return "airplane"
            case .request:  return "person.2.fill"
            }
        }
    }
}

enum TransactionsTabAction {
    case hero(TransactionsTabViewModel.HeroAction)
    case category(TransactionsTabViewModel.CategoryItem)
    case recentPayee(Beneficiary)
    case receiptDetail(PaymentReceipt)
    case seeAllHistory
}
