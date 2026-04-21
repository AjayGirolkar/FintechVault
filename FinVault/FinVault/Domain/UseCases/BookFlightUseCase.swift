import Foundation

protocol BookFlightUseCasing: Sendable {
    func execute(option: FlightOption, passengers: [FlightPassenger], sourceAccountID: UUID) async throws -> TravelBooking
}

struct BookFlightUseCase: BookFlightUseCasing {
    let bookingsRepository: any BookingsRepositorying
    let accountsRepository: any AccountsRepositorying
    let biometricAuthenticator: any BiometricAuthenticating
    let appAttestService: any AppAttestServicing
    let auditLog: any AuditLogRepositorying

    func execute(option: FlightOption, passengers: [FlightPassenger], sourceAccountID: UUID) async throws -> TravelBooking {
        guard !passengers.isEmpty else {
            throw VaultError.validation(.unknown)
        }

        do {
            try await biometricAuthenticator.authenticate(reason: "Authenticate to book flight")
        } catch {
            throw VaultError.payment(.reauthRequired)
        }

        _ = try? await appAttestService.assertion(for: option.id.uuidString.data(using: .utf8)!)

        let booking = try await bookingsRepository.bookFlight(
            option: option,
            passengers: passengers,
            sourceAccountID: sourceAccountID
        )

        try await auditLog.append(AuditEvent(
            id: UUID(),
            timestamp: Date(),
            kind: .travelBooking,
            outcome: .success,
            detail: "flight=\(option.segments.first?.flightNumber ?? "")"
        ))

        return booking
    }
}
