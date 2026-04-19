import Foundation

struct AuditEvent: Identifiable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable {
        case appLaunch
        case attestationSucceeded
        case attestationDegraded
        case biometricUnlockSucceeded
        case biometricUnlockFailed
        case biometricLockout
        case keyRotated
        case transferSubmitted
        case transferSucceeded
        case transferFailed
        case logout
    }

    enum Outcome: String, Codable, Sendable {
        case success
        case failure
        case info
    }

    let id: UUID
    let timestamp: Date
    let kind: Kind
    let outcome: Outcome
    let detail: String?
}
