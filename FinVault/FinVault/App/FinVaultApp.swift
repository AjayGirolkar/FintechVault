import SwiftUI
import MetricKit

@main
struct FinVaultApp: App {
    @State private var coordinator: AppCoordinator
    @State private var preferences: UserPreferences
    private let container: AppContainer

    init() {
        let container = AppContainer()
        self.container = container
        let preferences = UserPreferences()
        // Deterministic appearance for the UI-test screenshot harness (S-UI-4).
        if CommandLine.arguments.contains("-uiTestDark") {
            preferences.theme = .dark
        } else if CommandLine.arguments.contains("-uiTestLight") {
            preferences.theme = .light
        }
        _preferences = State(initialValue: preferences)
        _coordinator = State(initialValue: AppCoordinator(container: container, preferences: preferences))

        // MetricKit: crash + launch/hang/hitch diagnostics, no 3rd-party SDK (ADR-0004).
        MXMetricManager.shared.add(MetricsSubscriber.shared)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(coordinator)
                .environment(preferences)
                .task {
                    coordinator.handleAppLaunched()
                    await container.tokenProvider.startObservingAuthChanges()
                }
                .onOpenURL { url in
                    Task {
                        _ = try? await container.handleAuthCallback(url: url)
                    }
                }
        }
    }
}

private struct RootView: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(UserPreferences.self) private var preferences
    @Environment(\.scenePhase) private var scenePhase
    @State private var backgroundedAt: Date?

    var body: some View {
        @Bindable var coordinator = coordinator
        Group {
            if coordinator.root == .tabs {
                RootTabView(coordinator: coordinator.rootTabCoordinator())
            } else {
                NavigationStack(path: $coordinator.path) {
                    rootView(for: coordinator.root)
                        .navigationDestination(for: AppCoordinator.Route.self) { route in
                            destinationView(for: route)
                        }
                }
            }
        }
        .preferredColorScheme(preferences.theme.colorScheme)
        .tint(FinColors.accent)
        .onChange(of: scenePhase) { _, newValue in
            switch newValue {
            case .background:
                backgroundedAt = Date()
            case .active:
                guard let backgroundedAt else { return }
                let seconds = Date().timeIntervalSince(backgroundedAt)
                if seconds >= 30, coordinator.root == .tabs {
                    coordinator.requireUnlock(resumeTo: .tabs)
                }
                self.backgroundedAt = nil
            default:
                break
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
        case .auth:
            AppLoginView(
                factory: coordinator.authViewModelFactory(),
                config: AuthKitConfig(appName: "FinVault", appTagline: "Your Wealth. Secured."),
                onDemoLogin: coordinator.demoLoginSucceeded
            )
        case .unlock:
            UnlockView(viewModel: coordinator.unlockViewModel())
        case .tabs:
            RootTabView(coordinator: coordinator.rootTabCoordinator())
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
