import SwiftUI

@main
struct FinVaultApp: App {
    @State private var coordinator: AppCoordinator

    init() {
        let container = AppContainer()
        _coordinator = State(initialValue: AppCoordinator(container: container))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(coordinator)
                .task { coordinator.handleAppLaunched() }
        }
    }
}

private struct RootView: View {
    @Environment(AppCoordinator.self) private var coordinator

    var body: some View {
        @Bindable var coordinator = coordinator
        NavigationStack(path: $coordinator.path) {
            rootView(for: coordinator.root)
                .navigationDestination(for: AppCoordinator.Route.self) { route in
                    destinationView(for: route)
                }
        }
        .sheet(item: $coordinator.sheet) { sheet in
            switch sheet {
            case .transfer:
                if let transferCoordinator = coordinator.transferCoordinator {
                    TransferContainerView(coordinator: transferCoordinator)
                        .interactiveDismissDisabled()
                }
            }
        }
    }

    @ViewBuilder
    private func rootView(for route: AppCoordinator.Route) -> some View {
        switch route {
        case .splash:
            SplashView(onReady: coordinator.splashCompleted)
        case .onboarding:
            OnboardingView(viewModel: coordinator.onboardingViewModel())
        case .unlock:
            UnlockView(viewModel: coordinator.unlockViewModel())
        case .dashboard:
            DashboardView(viewModel: coordinator.dashboardViewModel())
        case .accountDetail(let id):
            AccountDetailView(viewModel: coordinator.accountDetailViewModel(accountID: id))
        case .settings:
            SettingsView(viewModel: coordinator.settingsViewModel())
        }
    }

    @ViewBuilder
    private func destinationView(for route: AppCoordinator.Route) -> some View {
        rootView(for: route)
    }
}
