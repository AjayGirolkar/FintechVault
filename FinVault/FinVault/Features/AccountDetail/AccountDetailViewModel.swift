import Observation
import Foundation

@Observable
@MainActor
final class AccountDetailViewModel {
    enum State: Equatable {
        case loading
        case loaded(AccountDetail)
        case error(VaultError)
    }

    private(set) var state: State = .loading
    let accountID: UUID
    private let useCase: any LoadAccountDetailUseCasing

    init(accountID: UUID, useCase: any LoadAccountDetailUseCasing) {
        self.accountID = accountID
        self.useCase = useCase
    }

    func onAppear() async {
        if case .loaded = state { return }
        await reload()
    }

    func reload() async {
        state = .loading
        do {
            let detail = try await useCase.execute(accountID: accountID)
            state = .loaded(detail)
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.validation(.unknown))
        }
    }
}
