import Foundation

protocol ExportDataUseCasing: Sendable {
    func execute() async throws -> String
}

struct ExportDataUseCase: ExportDataUseCasing {
    let biometricAuthenticator: any BiometricAuthenticating
    let auditLog: any AuditLogRepositorying

    func execute() async throws -> String {
        try await biometricAuthenticator.authenticate(
            reason: "Authenticate to request a data export."
        )
        let jobID = "EXP-\(UUID().uuidString.prefix(8).uppercased())"
        let event = AuditEvent(
            id: UUID(), timestamp: Date(),
            kind: .dataExportRequested, outcome: .info,
            detail: jobID
        )
        try await auditLog.append(event)
        return jobID
    }
}
