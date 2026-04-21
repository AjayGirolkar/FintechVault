import Observation
import SwiftUI

@Observable
@MainActor
final class AccountsTabCoordinator {
    var path: [AccountsRoute] = []
    var sheet: AccountsSheet?
    var onPayCardBill: ((UUID) -> Void)?

    let viewModel: AccountsTabViewModel
    private let container: AppContainer
    private var mandatesRepository: any MandatesRepositorying { container.mandatesRepository }

    init(container: AppContainer) {
        self.container = container
        self.viewModel = AccountsTabViewModel(
            useCase: container.makeLoadAccountsOverviewUseCase()
        )
        viewModel.onSelectAccount = { [weak self] id in self?.push(.accountDetail(id: id)) }
        viewModel.onSelectCard   = { [weak self] id in self?.push(.cardDetail(id: id)) }
        viewModel.onOpenBillsManagement = { [weak self] in self?.push(.billsManagement) }
        viewModel.onOpenMandatesList    = { [weak self] in self?.push(.mandatesList) }
        viewModel.onOpenStatements      = { [weak self] in
            self?.push(.statementsList(ownerID: UUID(), ownerName: "All accounts"))
        }
    }

    // MARK: – Navigation

    func push(_ route: AccountsRoute) {
        path.append(route)
    }

    func openAccountDetail(id: UUID) {
        path = [.accountDetail(id: id)]
    }

    func openSavedBill(id: UUID) {
        path = [.billsManagement, .savedBillDetail(id: id)]
    }

    // MARK: – Root view factory

    func rootView() -> some View {
        AccountsTabView(viewModel: viewModel)
            .navigationDestination(for: AccountsRoute.self) { [self] route in
                destination(for: route)
            }
            .sheet(item: Binding(
                get: { self.sheet },
                set: { self.sheet = $0 }
            )) { [self] sheetRoute in
                sheetView(for: sheetRoute)
            }
    }

    // MARK: – Destinations

    @ViewBuilder
    private func destination(for route: AccountsRoute) -> some View {
        switch route {
        case .accountDetail(let id):
            AccountDetailView(viewModel: AccountDetailViewModel(
                accountID: id,
                useCase: container.makeLoadAccountDetailUseCase()
            ))

        case .cardDetail(let id):
            CardDetailView(viewModel: makeCardDetailViewModel(cardID: id))

        case .cardStatement(let cardID):
            let cards = MockCardsRepository.seed()
            let name = cards.first(where: { $0.id == cardID })
                .map { "\($0.issuer) \($0.productName)" } ?? "Card"
            StatementsListView(viewModel: makeStatementsListViewModel(ownerID: cardID, ownerName: name))

        case .billsManagement:
            BillManagementView(viewModel: makeBillManagementViewModel())

        case .savedBillDetail(let id):
            SavedBillDetailView(viewModel: makeSavedBillDetailViewModel(billID: id))

        case .mandatesList:
            MandatesListView(viewModel: makeMandatesListViewModel())

        case .mandateDetail(let id):
            MandateDetailView(viewModel: MandateDetailViewModel(
                mandateID: id,
                repository: mandatesRepository,
                revokeUseCase: container.makeRevokeAutopayMandateUseCase()
            ))

        case .statementsList(let ownerID, let ownerName):
            StatementsListView(viewModel: makeStatementsListViewModel(ownerID: ownerID, ownerName: ownerName))

        case .statementDetail(let id, let ownerID, let ownerName, let periodStart, let periodEnd, let closingBalance, let isPDFAvailable):
            let statement = Statement(
                id: id,
                ownerID: ownerID,
                ownerName: ownerName,
                periodStart: periodStart,
                periodEnd: periodEnd,
                closingBalance: closingBalance,
                isPDFAvailable: isPDFAvailable
            )
            StatementDetailView(statement: statement)
        }
    }

    @ViewBuilder
    private func sheetView(for route: AccountsSheet) -> some View {
        switch route {
        case .autopayCreate(let billID, let billerName, let billerIcon):
            AutopayCreateView(viewModel: makeAutopayCreateViewModel(
                billID: billID,
                billerName: billerName,
                billerIcon: billerIcon
            ))
        }
    }

    // MARK: – ViewModel factories

    private func makeCardDetailViewModel(cardID: UUID) -> CardDetailViewModel {
        let vm = CardDetailViewModel(
            cardID: cardID,
            loadDetail: container.makeLoadCardDetailUseCase(),
            revealPAN: container.makeRevealCardPANUseCase()
        )
        vm.onPayNow = { [weak self] id in self?.onPayCardBill?(id) }
        vm.onViewStatements = { [weak self] id, name in
            self?.push(.statementsList(ownerID: id, ownerName: name))
        }
        return vm
    }

    private func makeBillManagementViewModel() -> BillManagementViewModel {
        let vm = BillManagementViewModel(
            billersRepository: container.billersRepository,
            mandatesRepository: mandatesRepository
        )
        vm.onSelectBill = { [weak self] id in self?.push(.savedBillDetail(id: id)) }
        vm.onAddBiller = { }
        return vm
    }

    private func makeSavedBillDetailViewModel(billID: UUID) -> SavedBillDetailViewModel {
        let vm = SavedBillDetailViewModel(
            billID: billID,
            billersRepository: container.billersRepository,
            mandatesRepository: mandatesRepository
        )
        vm.onCreateAutopay = { [weak self] id, name, icon in
            self?.sheet = .autopayCreate(billID: id, billerName: name, billerIcon: icon)
        }
        return vm
    }

    private func makeMandatesListViewModel() -> MandatesListViewModel {
        let vm = MandatesListViewModel(repository: mandatesRepository)
        vm.onSelectMandate = { [weak self] id in self?.push(.mandateDetail(id: id)) }
        return vm
    }

    private func makeStatementsListViewModel(ownerID: UUID, ownerName: String) -> StatementsListViewModel {
        let vm = StatementsListViewModel(
            ownerID: ownerID,
            ownerName: ownerName,
            useCase: container.makeLoadStatementsUseCase()
        )
        vm.onSelectStatement = { [weak self] statement in
            self?.push(.statementDetail(
                id: statement.id,
                ownerID: statement.ownerID,
                ownerName: statement.ownerName,
                periodStart: statement.periodStart,
                periodEnd: statement.periodEnd,
                closingBalance: statement.closingBalance,
                isPDFAvailable: statement.isPDFAvailable
            ))
        }
        return vm
    }

    private func makeAutopayCreateViewModel(billID: UUID, billerName: String, billerIcon: String) -> AutopayCreateViewModel {
        let vm = AutopayCreateViewModel(
            billID: billID,
            billerName: billerName,
            billerIcon: billerIcon,
            useCase: container.makeCreateAutopayMandateUseCase()
        )
        vm.onDismiss = { [weak self] in
            self?.sheet = nil
            Task { await self?.viewModel.reload() }
        }
        return vm
    }
}
