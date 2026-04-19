import Foundation
import LocalAuthentication

protocol LAContextProviding: Sendable {
    func makeContext() -> LAContextEvaluating
}

protocol LAContextEvaluating: AnyObject {
    var biometryType: LABiometryType { get }
    func canEvaluatePolicy(_ policy: LAPolicy, error: NSErrorPointer) -> Bool
    func evaluatePolicy(_ policy: LAPolicy, localizedReason: String) async throws -> Bool
}

extension LAContext: LAContextEvaluating {}

struct DefaultLAContextProvider: LAContextProviding {
    func makeContext() -> LAContextEvaluating { LAContext() }
}

enum BiometricAvailability: Sendable, Equatable {
    case available(LABiometryType)
    case notEnrolled
    case notAvailable
    case lockedOut
}

protocol BiometricAuthenticating: Sendable {
    func availability() -> BiometricAvailability
    func authenticate(reason: String) async throws
    func recordFailedAttempt() throws -> Int
    func resetAttempts() throws
    func lockoutRemaining() throws -> TimeInterval
}

struct BiometricAuthenticator: BiometricAuthenticating {
    private static let attemptCounterKey = "biometric.attemptCount"
    private static let lockoutUntilKey   = "biometric.lockoutUntil"
    private static let maxAttempts       = 3
    private static let lockoutDuration: TimeInterval = 30

    private let contextProvider: any LAContextProviding
    private let keychain: any KeychainServicing

    init(
        contextProvider: any LAContextProviding = DefaultLAContextProvider(),
        keychain: any KeychainServicing
    ) {
        self.contextProvider = contextProvider
        self.keychain = keychain
    }

    func availability() -> BiometricAvailability {
        let context = contextProvider.makeContext()
        var nsError: NSError?
        let canEvaluate = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &nsError)
        if canEvaluate {
            return .available(context.biometryType)
        }
        guard let error = nsError else { return .notAvailable }
        switch error.code {
        case LAError.biometryNotEnrolled.rawValue: return .notEnrolled
        case LAError.biometryLockout.rawValue:      return .lockedOut
        default:                                     return .notAvailable
        }
    }

    func authenticate(reason: String) async throws {
        if try lockoutRemaining() > 0 {
            throw VaultError.biometric(.lockedOut)
        }

        let context = contextProvider.makeContext()
        do {
            _ = try await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason)
            try resetAttempts()
        } catch let error as LAError {
            try handleLAError(error)
        } catch {
            throw VaultError.biometric(.unknown(code: (error as NSError).code))
        }
    }

    func recordFailedAttempt() throws -> Int {
        let next = (try currentAttemptCount()) + 1
        let data = withUnsafeBytes(of: Int32(next).bigEndian) { Data($0) }
        try keychain.set(data, for: Self.attemptCounterKey, protection: .whenPasscodeSetThisDeviceOnly)

        if next >= Self.maxAttempts {
            let until = Date().addingTimeInterval(Self.lockoutDuration)
            let timestamp = until.timeIntervalSince1970
            let bytes = withUnsafeBytes(of: timestamp) { Data($0) }
            try keychain.set(bytes, for: Self.lockoutUntilKey, protection: .whenPasscodeSetThisDeviceOnly)
        }
        return next
    }

    func resetAttempts() throws {
        try keychain.remove(Self.attemptCounterKey)
        try keychain.remove(Self.lockoutUntilKey)
    }

    func lockoutRemaining() throws -> TimeInterval {
        guard let data = try keychain.get(Self.lockoutUntilKey, prompt: nil) else { return 0 }
        let timestamp = data.withUnsafeBytes { $0.load(as: TimeInterval.self) }
        let remaining = timestamp - Date().timeIntervalSince1970
        return max(0, remaining)
    }

    private func currentAttemptCount() throws -> Int {
        guard let data = try keychain.get(Self.attemptCounterKey, prompt: nil) else { return 0 }
        let raw = data.withUnsafeBytes { $0.load(as: Int32.self).bigEndian }
        return Int(raw)
    }

    private func handleLAError(_ error: LAError) throws -> Never {
        _ = try? recordFailedAttempt()
        switch error.code {
        case .authenticationFailed: throw VaultError.biometric(.authenticationFailed)
        case .userCancel:            throw VaultError.biometric(.userCancelled)
        case .userFallback:          throw VaultError.biometric(.userCancelled)
        case .biometryNotAvailable:  throw VaultError.biometric(.notAvailable)
        case .biometryNotEnrolled:   throw VaultError.biometric(.notEnrolled)
        case .biometryLockout:       throw VaultError.biometric(.lockedOut)
        case .systemCancel:          throw VaultError.biometric(.systemCancel)
        default:                     throw VaultError.biometric(.unknown(code: error.code.rawValue))
        }
    }
}
