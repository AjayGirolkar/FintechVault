import Foundation

struct VaultBiometricAuthenticator: BiometricAuthenticating {
    private let inner: BiometricAuthenticator

    init(keychain: any KeychainServicing) {
        self.inner = BiometricAuthenticator(keychain: keychain)
    }

    func availability() -> BiometricAvailability {
        inner.availability()
    }

    func authenticate(reason: String) async throws {
        do {
            try await inner.authenticate(reason: reason)
        } catch let e as SecurityKitError {
            throw VaultError(e)
        }
    }
}

struct StubVaultBiometricAuthenticator: BiometricAuthenticating {
    enum Mode: Sendable {
        case alwaysSucceed
        case alwaysFail(VaultError)
    }

    let mode: Mode

    init(mode: Mode = .alwaysSucceed) {
        self.mode = mode
    }

    func availability() -> BiometricAvailability { .available(.faceID) }

    func authenticate(reason: String) async throws {
        switch mode {
        case .alwaysSucceed:         return
        case .alwaysFail(let error): throw error
        }
    }
}
