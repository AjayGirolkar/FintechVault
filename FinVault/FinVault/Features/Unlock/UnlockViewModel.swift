import Observation
import LocalAuthentication

@Observable
@MainActor
final class UnlockViewModel {
    private(set) var isAuthenticating: Bool = false
    private(set) var error: VaultError?
    private(set) var availability: BiometricAvailability = .notAvailable

    private let useCase: any UnlockUseCasing
    private let onUnlocked: () -> Void

    init(useCase: any UnlockUseCasing, onUnlocked: @escaping () -> Void) {
        self.useCase = useCase
        self.onUnlocked = onUnlocked
    }

    func onAppear() async {
        availability = useCase.availability()
    }

    var symbol: String {
        switch availability {
        case .available(let type):
            switch type {
            case .faceID: return "faceid"
            case .touchID: return "touchid"
            case .opticID: return "opticid"
            default: return "lock.fill"
            }
        default: return "lock.fill"
        }
    }

    var message: String {
        switch availability {
        case .available: return "Use biometrics or your device passcode to continue."
        case .notEnrolled: return "Set up Face ID or Touch ID in Settings, then return here."
        case .lockedOut: return "Biometrics are locked. Use your device passcode."
        case .notAvailable: return "This device can still use a passcode to unlock."
        }
    }

    var buttonLabel: String {
        switch availability {
        case .available: return "Unlock"
        case .lockedOut: return "Use passcode"
        default: return "Continue"
        }
    }

    func unlock() async {
        guard !isAuthenticating else { return }
        error = nil
        isAuthenticating = true
        defer { isAuthenticating = false }
        do {
            try await useCase.unlock()
            Haptics.success()
            onUnlocked()
        } catch let vaultError as VaultError {
            Haptics.error()
            error = vaultError
        } catch {
            self.error = .validation(.unknown)
        }
    }

    #if DEBUG
    func mockUnlock() {
        Haptics.success()
        onUnlocked()
    }
    #endif
}
