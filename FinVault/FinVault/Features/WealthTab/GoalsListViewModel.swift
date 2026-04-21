import Observation
import Foundation

@Observable
@MainActor
final class GoalsListViewModel {
    enum State {
        case loading
        case empty
        case loaded([FinancialGoal])
        case error(VaultError)
    }

    private(set) var state: State = .loading

    private let useCase: any LoadGoalsUseCasing
    var onSelectGoal: ((UUID) -> Void)?
    var onCreateGoal: (() -> Void)?

    init(useCase: any LoadGoalsUseCasing, onSelectGoal: ((UUID) -> Void)? = nil, onCreateGoal: (() -> Void)? = nil) {
        self.useCase = useCase
        self.onSelectGoal = onSelectGoal
        self.onCreateGoal = onCreateGoal
    }

    func onAppear() async {
        if case .loaded = state { return }
        await reload()
    }

    func reload() async {
        state = .loading
        do {
            let goals = try await useCase.execute()
            state = goals.isEmpty ? .empty : .loaded(goals)
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.wealth(.goalSaveFailed))
        }
    }

    func tapGoal(_ id: UUID) { onSelectGoal?(id) }
    func tapCreate() { onCreateGoal?() }
}
