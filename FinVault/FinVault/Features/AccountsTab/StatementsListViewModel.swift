import Observation
import Foundation

@Observable
@MainActor
final class StatementsListViewModel {
    enum State: Equatable {
        case loading
        case empty
        case loaded([Statement])
        case error(VaultError)
    }

    private(set) var state: State = .loading

    var onSelectStatement: ((Statement) -> Void)?

    private let ownerID: UUID
    private let ownerName: String
    private let useCase: any LoadStatementsUseCasing

    init(ownerID: UUID, ownerName: String, useCase: any LoadStatementsUseCasing) {
        self.ownerID = ownerID
        self.ownerName = ownerName
        self.useCase = useCase
    }

    func onAppear() async {
        if case .loaded = state { return }
        await reload()
    }

    func reload() async {
        state = .loading
        do {
            let all = try await useCase.execute(ownerID: ownerID)
            state = all.isEmpty ? .empty : .loaded(all)
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.validation(.unknown))
        }
    }

    func selectStatement(_ statement: Statement) { onSelectStatement?(statement) }
}
