import Observation
import Foundation

@Observable
@MainActor
final class GoalDetailViewModel {
    enum State {
        case loading
        case loaded(FinancialGoal)
        case error(VaultError)
    }

    private(set) var state: State = .loading
    var toastMessage: String?
    var isDeleting: Bool = false
    var showDeleteConfirm: Bool = false

    private let goalID: UUID
    private let goalsRepository: any GoalsRepositorying
    private let deleteUseCase: any DeleteGoalUseCasing
    var onEdit: ((UUID) -> Void)?
    var onDeleted: (() -> Void)?

    init(goalID: UUID, goalsRepository: any GoalsRepositorying,
         deleteUseCase: any DeleteGoalUseCasing,
         onEdit: ((UUID) -> Void)? = nil, onDeleted: (() -> Void)? = nil) {
        self.goalID = goalID
        self.goalsRepository = goalsRepository
        self.deleteUseCase = deleteUseCase
        self.onEdit = onEdit
        self.onDeleted = onDeleted
    }

    func onAppear() async {
        if case .loaded = state { return }
        await reload()
    }

    func reload() async {
        do {
            let goals = try await goalsRepository.fetchAll()
            if let goal = goals.first(where: { $0.id == goalID }) {
                state = .loaded(goal)
            } else {
                state = .error(.wealth(.holdingNotFound))
            }
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.wealth(.goalSaveFailed))
        }
    }

    func tapEdit() {
        if case .loaded(let goal) = state { onEdit?(goal.id) }
    }

    func confirmDelete() async {
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await deleteUseCase.execute(goalID: goalID)
            onDeleted?()
        } catch {
            toastMessage = (error as? VaultError)?.errorDescription ?? "Could not delete goal"
        }
    }
}
