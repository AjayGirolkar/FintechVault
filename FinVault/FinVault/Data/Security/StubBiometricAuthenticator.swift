import Foundation
import LocalAuthentication

struct StubBiometricAuthenticator: BiometricAuthenticating {
    enum Mode: Sendable {
        case alwaysSucceed
        case alwaysFail(VaultError)
    }

    let mode: Mode

    func availability() -> BiometricAvailability { .available(.faceID) }

    func authenticate(reason: String) async throws {
        switch mode {
        case .alwaysSucceed:         return
        case .alwaysFail(let error): throw error
        }
    }

    func recordFailedAttempt() throws -> Int { 0 }
    func resetAttempts() throws {}
    func lockoutRemaining() throws -> TimeInterval { 0 }
}

struct StubAppAttestService: AppAttestServicing {
    let result: AttestationResult

    init(result: AttestationResult = .degraded(reason: "stub")) {
        self.result = result
    }

    func prepare() async -> AttestationResult { result }
    func assertion(for request: Data) async throws -> Data { Data([0xAA]) }
}
