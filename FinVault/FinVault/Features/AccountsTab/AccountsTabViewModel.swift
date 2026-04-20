import Observation
import Foundation

@Observable
@MainActor
final class AccountsTabViewModel {
    enum State: Equatable {
        case loading
        case loaded([Account])
        case error(VaultError)
    }

    private(set) var state: State = .loading

    private let loadDashboard: any LoadDashboardUseCasing
    var onSelectAccount: ((UUID) -> Void)?

    init(
        loadDashboard: any LoadDashboardUseCasing,
        onSelectAccount: ((UUID) -> Void)? = nil
    ) {
        self.loadDashboard = loadDashboard
        self.onSelectAccount = onSelectAccount
    }

    func onAppear() async {
        if case .loaded = state { return }
        await reload()
    }

    func reload() async {
        state = .loading
        do {
            let snapshot = try await loadDashboard.execute()
            state = .loaded(snapshot.accounts)
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.validation(.unknown))
        }
    }

    func selectAccount(_ id: UUID) { onSelectAccount?(id) }
}
