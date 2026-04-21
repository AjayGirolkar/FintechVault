import Observation
import Foundation

@Observable
@MainActor
final class AccountsTabViewModel {
    enum State: Equatable {
        case loading
        case loaded(AccountsOverview)
        case error(VaultError)
    }

    private(set) var state: State = .loading

    var onSelectAccount: ((UUID) -> Void)?
    var onSelectCard: ((UUID) -> Void)?
    var onOpenBillsManagement: (() -> Void)?
    var onOpenMandatesList: (() -> Void)?
    var onOpenStatements: (() -> Void)?

    private let useCase: any LoadAccountsOverviewUseCasing

    init(useCase: any LoadAccountsOverviewUseCasing) {
        self.useCase = useCase
    }

    func onAppear() async {
        if case .loaded = state { return }
        await reload()
    }

    func reload() async {
        state = .loading
        do {
            let overview = try await useCase.execute()
            state = .loaded(overview)
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.validation(.unknown))
        }
    }

    func selectAccount(_ id: UUID) { onSelectAccount?(id) }
    func selectCard(_ id: UUID) { onSelectCard?(id) }
    func openBillsManagement() { onOpenBillsManagement?() }
    func openMandatesList() { onOpenMandatesList?() }
    func openStatements() { onOpenStatements?() }
}
