import Observation
import SwiftUI

@Observable
@MainActor
final class HomeCoordinator {
    var path: [HomeRoute] = []

    let viewModel: HomeTabViewModel

    private let notificationsListViewModel: NotificationsListViewModel
    private let spendingInsightsViewModel: SpendingInsightsViewModel

    init(
        container: AppContainer,
        preferences: UserPreferences
    ) {
        self.viewModel = HomeTabViewModel(
            useCase: container.makeLoadHomeSnapshotUseCase(),
            preferences: preferences
        )

        self.notificationsListViewModel = NotificationsListViewModel(
            repository: container.notificationsRepository,
            onOpenDeepLink: { _ in }
        )

        self.spendingInsightsViewModel = SpendingInsightsViewModel(
            useCase: container.makeLoadSpendingInsightsUseCase()
        )
    }

    func configureRouting(
        onOpenWealth: @escaping () -> Void,
        onOpenAccountDetail: @escaping (UUID) -> Void,
        onOpenTransactions: @escaping (HomeTabViewModel.QuickAction) -> Void,
        onOpenPayee: @escaping (Beneficiary) -> Void,
        onOpenSavedBill: @escaping (SavedBill) -> Void,
        onOpenDeepLink: @escaping (AppNotification.DeepLink) -> Void,
        onOpenOffer: @escaping (Offer.DeepLink) -> Void
    ) {
        viewModel.configureRouting(
            onTapHero: onOpenWealth,
            onTapAccount: onOpenAccountDetail,
            onTapQuickAction: onOpenTransactions,
            onTapPayee: onOpenPayee,
            onTapUpcomingBill: onOpenSavedBill,
            onTapNotifications: { [weak self] in
                self?.path.append(.notificationsList)
            },
            onTapOffer: onOpenOffer,
            onTapInsights: { [weak self] in
                self?.path.append(.spendingInsights)
            }
        )
        notificationsListViewModel.onOpenDeepLink = onOpenDeepLink
    }

    func rootView() -> some View {
        HomeTabView(viewModel: self.viewModel)
            .navigationDestination(for: HomeRoute.self) { route in
                switch route {
                case .root:
                    HomeTabView(viewModel: self.viewModel)
                case .notificationsList:
                    NotificationsListView(viewModel: self.notificationsListViewModel)
                case .notificationDetail:
                    EmptyStateView(title: "Coming soon")
                case .spendingInsights:
                    InsightsView(viewModel: self.spendingInsightsViewModel)
                }
            }
    }
}
