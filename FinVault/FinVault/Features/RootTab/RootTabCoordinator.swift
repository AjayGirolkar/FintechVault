import Observation
import SwiftUI

@Observable
@MainActor
final class RootTabCoordinator {
    var selectedTab: TabID = .home

    var homeCoordinator: HomeCoordinator
    var wealthCoordinator: WealthCoordinator
    var transactionsCoordinator: TransactionsTabCoordinator
    var accountsCoordinator: AccountsTabCoordinator
    var profileCoordinator: ProfileTabCoordinator

    private let preferences: UserPreferences

    init(container: AppContainer, preferences: UserPreferences, onLogout: @escaping () -> Void) {
        self.preferences = preferences

        self.transactionsCoordinator = TransactionsTabCoordinator(container: container, onTransferFinished: {})
        self.accountsCoordinator = AccountsTabCoordinator(container: container)
        self.profileCoordinator = ProfileTabCoordinator(container: container, onLogout: onLogout)

        self.homeCoordinator = HomeCoordinator(container: container, preferences: preferences)
        self.wealthCoordinator = WealthCoordinator(container: container, preferences: preferences)

        self.homeCoordinator.configureRouting(
            onOpenWealth: { [weak self] in self?.openWealth() },
            onOpenAccountDetail: { [weak self] id in self?.openAccountDetail(id) },
            onOpenTransactions: { [weak self] action in self?.openQuickAction(action) },
            onOpenPayee: { [weak self] payee in self?.openPayee(payee) },
            onOpenSavedBill: { [weak self] bill in self?.openSavedBill(bill) },
            onOpenDeepLink: { [weak self] deepLink in self?.openNotificationDeepLink(deepLink) },
            onOpenOffer: { [weak self] deepLink in self?.openOfferDeepLink(deepLink) }
        )

        self.accountsCoordinator.onPayCardBill = { [weak self] _ in
            self?.selectedTab = .transactions
        }

        self.transactionsCoordinator.onTransferFinished = { [weak self] in
            Task { @MainActor in
                await self?.homeCoordinator.viewModel.reload()
                await self?.accountsCoordinator.viewModel.reload()
            }
        }
    }

    func openWealth() {
        selectedTab = .wealth
    }

    func openAccountDetail(_ id: UUID) {
        selectedTab = .accounts
        accountsCoordinator.openAccountDetail(id: id)
    }

    func openQuickAction(_ action: HomeTabViewModel.QuickAction) {
        selectedTab = .transactions
        transactionsCoordinator.openFromHomeQuickAction(action)
    }

    func openPayee(_ payee: Beneficiary) {
        selectedTab = .transactions
        transactionsCoordinator.openFromRecentPayee(payee)
    }

    func openSavedBill(_ bill: SavedBill) {
        selectedTab = .accounts
        accountsCoordinator.openSavedBill(id: bill.id)
    }

    func openNotificationDeepLink(_ deepLink: AppNotification.DeepLink) {
        switch deepLink {
        case .wealth:
            selectedTab = .wealth
        case .transactions:
            selectedTab = .transactions
        case .accounts:
            selectedTab = .accounts
        case .profile:
            selectedTab = .profile
        case .none:
            break
        }
    }

    func openOfferDeepLink(_ deepLink: Offer.DeepLink) {
        switch deepLink {
        case .wealth:
            selectedTab = .wealth
        case .transactions:
            selectedTab = .transactions
        case .accounts:
            selectedTab = .accounts
        case .profile:
            selectedTab = .profile
        }
    }
}
