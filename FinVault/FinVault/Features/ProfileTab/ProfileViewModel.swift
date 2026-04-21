import Observation

@Observable
@MainActor
final class ProfileViewModel {
    enum State {
        case loading
        case loaded(ProfileSnapshot)
        case error(VaultError)
    }

    private(set) var state: State = .loading
    private(set) var showLogoutConfirmation: Bool = false

    private let useCase: any LoadProfileUseCasing
    private let onNavigate: (ProfileRoute) -> Void
    private let onLogout: () -> Void

    init(
        useCase: any LoadProfileUseCasing,
        onNavigate: @escaping (ProfileRoute) -> Void,
        onLogout: @escaping () -> Void
    ) {
        self.useCase = useCase
        self.onNavigate = onNavigate
        self.onLogout = onLogout
    }

    func onAppear() async {
        state = .loading
        do {
            let snapshot = try await useCase.execute()
            state = .loaded(snapshot)
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.validation(.unknown))
        }
    }

    func navigate(to route: ProfileRoute) { onNavigate(route) }

    func confirmLogout() { showLogoutConfirmation = true }
    func cancelLogout() { showLogoutConfirmation = false }
    func logout() { showLogoutConfirmation = false; onLogout() }
}
