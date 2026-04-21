import Foundation

protocol LoadGoalsUseCasing: Sendable {
    func execute() async throws -> [FinancialGoal]
}

protocol UpsertGoalUseCasing: Sendable {
    func execute(_ goal: FinancialGoal) async throws -> FinancialGoal
}

protocol DeleteGoalUseCasing: Sendable {
    func execute(goalID: UUID) async throws
}

struct LoadGoalsUseCase: LoadGoalsUseCasing {
    let repository: any GoalsRepositorying
    func execute() async throws -> [FinancialGoal] {
        try await repository.fetchAll()
    }
}

struct UpsertGoalUseCase: UpsertGoalUseCasing {
    let repository: any GoalsRepositorying
    func execute(_ goal: FinancialGoal) async throws -> FinancialGoal {
        try await repository.upsert(goal)
    }
}

struct DeleteGoalUseCase: DeleteGoalUseCasing {
    let repository: any GoalsRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let auditLog: any AuditLogRepositorying

    func execute(goalID: UUID) async throws {
        do {
            try await biometricAuthenticator.authenticate(reason: "Delete this goal")
        } catch {
            throw VaultError.biometric(.authenticationFailed)
        }
        try await repository.delete(goalID: goalID)
        try? await auditLog.append(AuditEvent(id: UUID(), timestamp: Date(), kind: .goalDeleted, outcome: .success, detail: goalID.uuidString))
    }
}
