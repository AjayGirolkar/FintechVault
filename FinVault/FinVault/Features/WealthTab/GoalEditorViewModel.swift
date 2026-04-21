import Observation
import Foundation

@Observable
@MainActor
final class GoalEditorViewModel {
    var icon: String = "star.fill"
    var name: String = ""
    var targetAmountText: String = ""
    var targetDate: Date = Calendar.current.date(byAdding: .year, value: 3, to: Date()) ?? Date()
    var monthlyContributionText: String = ""
    var isSaving: Bool = false
    var validationError: String?

     let goalID: UUID?
    private let goalsRepository: any GoalsRepositorying
    private let upsertUseCase: any UpsertGoalUseCasing
    var onSaved: (() -> Void)?

    let availableIcons = ["house.fill", "airplane.departure", "graduationcap.fill",
                          "car.fill", "heart.fill", "star.fill", "briefcase.fill", "gift.fill"]

    init(goalID: UUID?, goalsRepository: any GoalsRepositorying,
         upsertUseCase: any UpsertGoalUseCasing, onSaved: (() -> Void)? = nil) {
        self.goalID = goalID
        self.goalsRepository = goalsRepository
        self.upsertUseCase = upsertUseCase
        self.onSaved = onSaved
    }

    func onAppear() async {
        guard let goalID else { return }
        do {
            let goals = try await goalsRepository.fetchAll()
            if let existing = goals.first(where: { $0.id == goalID }) {
                icon = existing.icon
                name = existing.name
                targetAmountText = "\(NSDecimalNumber(decimal: existing.targetAmount.amount).intValue)"
                targetDate = existing.targetDate
                monthlyContributionText = "\(NSDecimalNumber(decimal: existing.monthlyContribution.amount).intValue)"
            }
        } catch {}
    }

    func save() async {
        validationError = nil
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else {
            validationError = "Enter a goal name"
            return
        }
        guard let targetAmt = Decimal(string: targetAmountText), targetAmt > 0 else {
            validationError = "Enter a valid target amount"
            return
        }
        let contribution = Decimal(string: monthlyContributionText) ?? 0

        isSaving = true
        defer { isSaving = false }

        let goal = FinancialGoal(
            id: goalID ?? UUID(),
            icon: icon,
            name: name,
            targetAmount: Money(amount: targetAmt),
            currentAmount: .zero,
            targetDate: targetDate,
            monthlyContribution: Money(amount: contribution),
            linkedHoldingIDs: []
        )
        do {
            _ = try await upsertUseCase.execute(goal)
            onSaved?()
        } catch {
            validationError = "Could not save goal. Try again."
        }
    }
}
