import Observation
import SwiftUI

@Observable
@MainActor
final class AccountsTabCoordinator {
    var path: [AccountsRoute] = []
    let viewModel: AccountsTabViewModel

    private let container: AppContainer

    init(container: AppContainer) {
        self.container = container
        self.viewModel = AccountsTabViewModel(
            loadDashboard: container.makeLoadDashboardUseCase()
        )
        self.viewModel.onSelectAccount = { [weak self] id in
            self?.openAccountDetail(id: id)
        }
    }

    func openAccountDetail(id: UUID) {
        path = [.accountDetail(id: id)]
    }

    func openSavedBill(id: UUID) {
        path = [.savedBill(id: id)]
    }

    func rootView() -> some View {
        AccountsTabView(viewModel: viewModel)
            .navigationDestination(for: AccountsRoute.self) { route in
                switch route {
                case .accountDetail(let id):
                    AccountDetailView(viewModel: AccountDetailViewModel(accountID: id, useCase: self.container.makeLoadAccountDetailUseCase()))
                case .savedBill:
                    EmptyStateView(title: "Saved bill details coming soon")
                }
            }
    }
}
