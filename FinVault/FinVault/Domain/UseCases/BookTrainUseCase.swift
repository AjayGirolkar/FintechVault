import Foundation

protocol BookTrainUseCasing: Sendable {
    func execute(option: TrainOption, classCode: TrainClass.Code, passengers: [TrainPassenger], sourceAccountID: UUID) async throws -> TravelBooking
}

struct BookTrainUseCase: BookTrainUseCasing {
    let bookingsRepository: any BookingsRepositorying
    let accountsRepository: any AccountsRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let appAttestService: any AppAttestServicing
    let auditLog: any AuditLogRepositorying

    func execute(option: TrainOption, classCode: TrainClass.Code, passengers: [TrainPassenger], sourceAccountID: UUID) async throws -> TravelBooking {
        guard !passengers.isEmpty, passengers.count <= 4 else {
            throw VaultError.validation(.unknown)
        }

        do {
            try await biometricAuthenticator.authenticate(reason: "Authenticate to book train ticket")
        } catch {
            throw VaultError.payment(.reauthRequired)
        }

        _ = try? await appAttestService.assertion(for: option.id.uuidString.data(using: .utf8)!)

        let booking = try await bookingsRepository.bookTrain(
            option: option,
            classCode: classCode,
            passengers: passengers,
            sourceAccountID: sourceAccountID
        )

        try await auditLog.append(AuditEvent(
            id: UUID(),
            timestamp: Date(),
            kind: .travelBooking,
            outcome: .success,
            detail: "train=\(option.trainNumber)"
        ))

        return booking
    }
}
