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
        case wealthAccountLinked
        case sipPaused
        case sipResumed
        case sipCancelled
        case goalDeleted
        case cardPANRevealed
        case autopayCreated
        case autopayRevoked
        case qrScanned
        case upiPayment
        case collectRequest
        case billPayment
        case rechargePurchase
        case travelBooking
        case beneficiaryAdd
        case beneficiaryRemoved
        case aadhaarRevealed
        case profileEdited
        case addressEdited
        case paymentLimitsChanged
        case dataExportRequested
        case accountDeletionRequested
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
