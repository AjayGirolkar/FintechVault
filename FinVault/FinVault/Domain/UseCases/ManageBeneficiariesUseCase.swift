import Foundation

protocol ManageBeneficiariesUseCasing: Sendable {
    func fetchAll() async throws -> [Beneficiary]
    func add(displayName: String, vpa: String, bankName: String?, ifsc: String?) async throws -> Beneficiary
    func update(_ beneficiary: Beneficiary) async throws
    func remove(id: UUID) async throws
    func setFavourite(id: UUID, isFavourite: Bool) async throws
}

struct ManageBeneficiariesUseCase: ManageBeneficiariesUseCasing {
    let beneficiariesRepository: any BeneficiariesRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let auditLog: any AuditLogRepositorying

    func fetchAll() async throws -> [Beneficiary] {
        try await beneficiariesRepository.fetchAll()
    }

    func add(displayName: String, vpa: String, bankName: String?, ifsc: String?) async throws -> Beneficiary {
        try await biometricAuthenticator.authenticate(
            reason: "Authenticate to add a beneficiary."
        )
        let beneficiary = Beneficiary(
            id: UUID(),
            displayName: displayName,
            vpa: vpa,
            bankName: bankName,
            ifsc: ifsc
        )
        try await beneficiariesRepository.add(beneficiary)
        let event = AuditEvent(
            id: UUID(), timestamp: Date(),
            kind: .beneficiaryAdd, outcome: .success,
            detail: displayName
        )
        try await auditLog.append(event)
        return beneficiary
    }

    func update(_ beneficiary: Beneficiary) async throws {
        try await biometricAuthenticator.authenticate(
            reason: "Authenticate to update beneficiary."
        )
        try await beneficiariesRepository.update(beneficiary)
    }

    func remove(id: UUID) async throws {
        try await biometricAuthenticator.authenticate(
            reason: "Authenticate to remove beneficiary."
        )
        try await beneficiariesRepository.remove(id: id)
        let event = AuditEvent(
            id: UUID(), timestamp: Date(),
            kind: .beneficiaryRemoved, outcome: .success,
            detail: nil
        )
        try await auditLog.append(event)
    }

    func setFavourite(id: UUID, isFavourite: Bool) async throws {
        try await beneficiariesRepository.setFavourite(id: id, isFavourite: isFavourite)
    }
}
