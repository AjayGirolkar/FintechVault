import SwiftUI
import OSLog

@Observable
@MainActor
final class AppCoordinator {
    enum Route: Hashable {
        case splash
        case onboarding
        case unlock
        case dashboard
        case accountDetail(accountID: UUID)
        case settings
    }

    enum Sheet: Identifiable, Hashable {
        case transfer
        var id: Self { self }
    }

    var root: Route = .splash
    var path: [Route] = []
    var sheet: Sheet?
    var transferCoordinator: TransferCoordinator?

    let container: AppContainer
    private let onboardingCompletedKey = "hasCompletedOnboarding"

    private var dashboardViewModelCache: DashboardViewModel?
    private var accountDetailViewModelCache: [UUID: AccountDetailViewModel] = [:]
    private var settingsViewModelCache: SettingsViewModel?
    private var unlockViewModelCache: UnlockViewModel?
    private var onboardingViewModelCache: OnboardingViewModel?

    init(container: AppContainer) {
        self.container = container
    }

    func dashboardViewModel() -> DashboardViewModel {
        if let existing = dashboardViewModelCache { return existing }
        let vm = DashboardViewModel(
            useCase: container.makeLoadDashboardUseCase(),
            onSelectAccount: { [weak self] id in self?.selectAccount(id) },
            onOpenTransfer: { [weak self] in self?.presentTransfer() },
            onOpenSettings: { [weak self] in self?.openSettings() }
        )
        dashboardViewModelCache = vm
        return vm
    }

    func accountDetailViewModel(accountID: UUID) -> AccountDetailViewModel {
        if let existing = accountDetailViewModelCache[accountID] { return existing }
        let vm = AccountDetailViewModel(
            accountID: accountID,
            useCase: container.makeLoadAccountDetailUseCase()
        )
        accountDetailViewModelCache[accountID] = vm
        return vm
    }

    func settingsViewModel() -> SettingsViewModel {
        if let existing = settingsViewModelCache { return existing }
        let vm = SettingsViewModel(
            unlock: container.makeUnlockUseCase(),
            rotateKey: container.makeRotateKeyUseCase(),
            auditLog: container.auditLogRepository,
            appAttest: container.appAttestService,
            onLogout: { [weak self] in self?.logout() }
        )
        settingsViewModelCache = vm
        return vm
    }

    func unlockViewModel() -> UnlockViewModel {
        if let existing = unlockViewModelCache { return existing }
        let vm = UnlockViewModel(
            useCase: container.makeUnlockUseCase(),
            onUnlocked: { [weak self] in self?.unlockSucceeded() }
        )
        unlockViewModelCache = vm
        return vm
    }

    func onboardingViewModel() -> OnboardingViewModel {
        if let existing = onboardingViewModelCache { return existing }
        let vm = OnboardingViewModel(onComplete: { [weak self] in self?.completeOnboarding() })
        onboardingViewModelCache = vm
        return vm
    }

    private func invalidateSessionViewModels() {
        dashboardViewModelCache = nil
        accountDetailViewModelCache.removeAll()
        settingsViewModelCache = nil
    }

    func push(_ route: Route) { path.append(route) }

    func pop() {
        guard !path.isEmpty else { return }
        path.removeLast()
    }

    func replaceRoot(_ route: Route) {
        path.removeAll()
        root = route
    }

    func handleAppLaunched() {
        Logger.app.info("App launched; routing to splash")
        root = .splash
    }

    func splashCompleted() {
        if container.isUITesting {
            UserDefaults.standard.set(true, forKey: onboardingCompletedKey)
            replaceRoot(.unlock)
            return
        }
        let completedOnboarding = UserDefaults.standard.bool(forKey: onboardingCompletedKey)
        replaceRoot(completedOnboarding ? .unlock : .onboarding)
    }

    func completeOnboarding() {
        UserDefaults.standard.set(true, forKey: onboardingCompletedKey)
        replaceRoot(.unlock)
    }

    func unlockSucceeded() {
        replaceRoot(.dashboard)
    }

    func selectAccount(_ id: UUID) {
        push(.accountDetail(accountID: id))
    }

    func openSettings() {
        push(.settings)
    }

    func presentTransfer() {
        transferCoordinator = TransferCoordinator(container: container) { [weak self] in
            self?.sheet = nil
            self?.transferCoordinator = nil
            Task { @MainActor in
                if let coordinator = self {
                    await coordinator.reloadDashboardAfterTransfer()
                }
            }
        }
        sheet = .transfer
    }

    private func reloadDashboardAfterTransfer() async {
        await dashboardViewModelCache?.reload()
        accountDetailViewModelCache.removeAll()
    }

    func logout() {
        invalidateSessionViewModels()
        path.removeAll()
        replaceRoot(.unlock)
    }
}
