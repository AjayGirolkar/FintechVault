import Foundation

protocol UpsertAddressUseCasing: Sendable {
    func upsert(address: Address) async throws
    func delete(id: UUID) async throws
    func setPrimary(id: UUID) async throws
}

struct UpsertAddressUseCase: UpsertAddressUseCasing {
    let addressesRepository: any AddressesRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let auditLog: any AuditLogRepositorying

    func upsert(address: Address) async throws {
        try await biometricAuthenticator.authenticate(
            reason: "Authenticate to save address."
        )
        try await addressesRepository.upsert(address)
        let event = AuditEvent(
            id: UUID(), timestamp: Date(),
            kind: .addressEdited, outcome: .success,
            detail: address.label
        )
        try await auditLog.append(event)
    }

    func delete(id: UUID) async throws {
        try await biometricAuthenticator.authenticate(
            reason: "Authenticate to delete address."
        )
        try await addressesRepository.delete(id: id)
        let event = AuditEvent(
            id: UUID(), timestamp: Date(),
            kind: .addressEdited, outcome: .success,
            detail: "deleted"
        )
        try await auditLog.append(event)
    }

    func setPrimary(id: UUID) async throws {
        try await addressesRepository.setPrimary(id: id)
    }
}
