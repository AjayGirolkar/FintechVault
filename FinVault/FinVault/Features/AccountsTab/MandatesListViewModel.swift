import Observation
import Foundation

@Observable
@MainActor
final class MandatesListViewModel {
    enum State: Equatable {
        case loading
        case empty
        case loaded([AutopayMandate])
        case error(VaultError)
    }

    private(set) var state: State = .loading
    var onSelectMandate: ((UUID) -> Void)?

    private let repository: any MandatesRepositorying

    init(repository: any MandatesRepositorying) {
        self.repository = repository
    }

    func onAppear() async {
        if case .loaded = state { return }
        await reload()
    }

    func reload() async {
        state = .loading
        do {
            let all = try await repository.fetchAll()
            state = all.isEmpty ? .empty : .loaded(all)
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.validation(.unknown))
        }
    }

    func selectMandate(_ id: UUID) { onSelectMandate?(id) }
}
