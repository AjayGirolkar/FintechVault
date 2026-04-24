import Foundation
import OSLog

@Observable
@MainActor
final class BiometricUnlockViewModel {
    private(set) var isAvailable: Bool = false
    private(set) var isUnlocked: Bool = false
    var errorMessage: String?

    private let authenticator: any BiometricAuthenticating
    private let onUnlocked: () -> Void

    init(authenticator: any BiometricAuthenticating, onUnlocked: @escaping () -> Void) {
        self.authenticator = authenticator
        switch authenticator.availability() {
        case .available: isAvailable = true
        default: isAvailable = false
        }
        self.onUnlocked = onUnlocked
    }

    func unlock() async {
        do {
            try await authenticator.authenticate(reason: "Unlock FinVault")
            isUnlocked = true
            errorMessage = nil
            onUnlocked()
        } catch {
            Logger.security.error("Biometric unlock failed: \(error)")
            errorMessage = error.localizedDescription
        }
    }
}
