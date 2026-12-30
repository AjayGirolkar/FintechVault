import SwiftUI
import OSLog

@Observable
@MainActor
final class AppCoordinator {
    enum Route: Hashable {
        case splash
        case onboarding
        case auth
        case unlock
        case tabs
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
    let preferences: UserPreferences
    private let onboardingCompletedKey = "hasCompletedOnboarding"
    private let authCompletedKey = "hasCompletedAuth"
    private var resumeRootAfterUnlock: Route?

    private var dashboardViewModelCache: DashboardViewModel?
    private var accountDetailViewModelCache: [UUID: AccountDetailViewModel] = [:]
    private var settingsViewModelCache: SettingsViewModel?
    private var unlockViewModelCache: UnlockViewModel?
    private var onboardingViewModelCache: OnboardingViewModel?
    private var rootTabCoordinatorCache: RootTabCoordinator?
    private var authViewModelFactoryCache: AuthViewModelFactory?

    init(container: AppContainer, preferences: UserPreferences) {
        self.container = container
        self.preferences = preferences
    }

    func rootTabCoordinator() -> RootTabCoordinator {
        if let existing = rootTabCoordinatorCache { return existing }
        let coordinator = RootTabCoordinator(
            container: container,
            preferences: preferences,
            onLogout: { [weak self] in self?.logout() }
        )
        rootTabCoordinatorCache = coordinator
        return coordinator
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

    func authViewModelFactory() -> AuthViewModelFactory {
        if let existing = authViewModelFactoryCache { return existing }
        let factory = AuthViewModelFactory(
            sessionStore: container.authSessionStore,
            signIn: container.signInUseCase,
            signUp: container.signUpUseCase,
            resetPassword: container.resetPasswordUseCase,
            tokenProvider: container.tokenProvider,
            accountStore: container.authUserStore,
            socialAuth: container.socialAuthService,
            phoneAuth: container.phoneAuthService,
            emailLinkAuth: container.emailLinkAuthService,
            onAuthenticated: { [weak self] in self?.authSucceeded() }
        )
        authViewModelFactoryCache = factory
        return factory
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
            replaceRoot(container.uiTestSkipUnlock ? .tabs : .unlock)
            return
        }
        let completedOnboarding = UserDefaults.standard.bool(forKey: onboardingCompletedKey)
        guard completedOnboarding else {
            replaceRoot(.onboarding)
            return
        }
        let isAuthenticated = UserDefaults.standard.bool(forKey: authCompletedKey)
        replaceRoot(isAuthenticated ? .tabs : .auth)
    }

    func completeOnboarding() {
        UserDefaults.standard.set(true, forKey: onboardingCompletedKey)
        replaceRoot(.auth)
    }

    func authSucceeded() {
        Logger.app.info("Auth succeeded; routing to tabs")
        UserDefaults.standard.set(true, forKey: authCompletedKey)
        authViewModelFactoryCache = nil
        replaceRoot(.tabs)
    }

    /// Offline demo login: no Supabase call. Flips the container onto Mock repositories, then follows
    /// the normal post-auth path so routing/persistence behave exactly like a real sign-in.
    func demoLoginSucceeded() {
        Logger.app.info("Demo login; using offline mock repositories")
        container.isDemoMode = true
        UserDefaults.standard.set(true, forKey: AppContainer.demoModeKey)
        authSucceeded()
    }

    func unlockSucceeded() {
        let next = resumeRootAfterUnlock ?? .tabs
        resumeRootAfterUnlock = nil
        replaceRoot(next)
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
        // Drop the Supabase session (in-memory JWT + persisted refresh token) so the next user starts
        // anonymous — otherwise stale tokens would keep returning the previous persona's RLS-scoped data.
        let tokenProvider = container.tokenProvider
        Task { try? await tokenProvider.clearTokens() }
        invalidateSessionViewModels()
        rootTabCoordinatorCache = nil
        authViewModelFactoryCache = nil
        unlockViewModelCache = nil
        UserDefaults.standard.removeObject(forKey: authCompletedKey)
        // Next launch starts live again. (Already-resolved lazy repos stay mock for this process.)
        UserDefaults.standard.removeObject(forKey: AppContainer.demoModeKey)
        path.removeAll()
        replaceRoot(.auth)
    }

    func requireUnlock(resumeTo route: Route) {
        guard root != .unlock else { return }
        resumeRootAfterUnlock = route
        replaceRoot(.unlock)
    }
}
