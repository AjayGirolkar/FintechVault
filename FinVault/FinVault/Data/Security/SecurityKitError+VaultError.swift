import Foundation

extension VaultError {
    init(_ error: SecurityKitError) {
        switch error {
        case .biometric(let f):    self = .biometric(BiometricFailure(f))
        case .keychain(let f):     self = .keychain(KeychainFailure(f))
        case .crypto(let f):       self = .crypto(CryptoFailure(f))
        case .attestation(let f):  self = .attestation(AttestationFailure(f))
        }
    }
}

extension BiometricFailure {
    init(_ f: SecurityKitError.BiometricFailure) {
        switch f {
        case .authenticationFailed: self = .authenticationFailed
        case .userCancelled:        self = .userCancelled
        case .notAvailable:         self = .notAvailable
        case .notEnrolled:          self = .notEnrolled
        case .lockedOut:            self = .lockedOut
        case .systemCancel:         self = .systemCancel
        case .unknown(let c):       self = .unknown(code: c)
        }
    }
}

extension KeychainFailure {
    init(_ f: SecurityKitError.KeychainFailure) {
        switch f {
        case .itemNotFound:          self = .itemNotFound
        case .duplicate:             self = .duplicate
        case .authFailed:            self = .authFailed
        case .interactionNotAllowed: self = .interactionNotAllowed
        case .unhandled(let s):      self = .unhandled(status: s)
        }
    }
}

extension CryptoFailure {
    init(_ f: SecurityKitError.CryptoFailure) {
        switch f {
        case .keyGenerationFailed:  self = .keyGenerationFailed
        case .invalidCiphertext:    self = .invalidCiphertext
        case .authenticationFailed: self = .authenticationFailed
        }
    }
}

extension AttestationFailure {
    init(_ f: SecurityKitError.AttestationFailure) {
        switch f {
        case .unsupported:         self = .unsupported
        case .keyGenerationFailed: self = .keyGenerationFailed
        case .assertionFailed:     self = .assertionFailed
        }
    }
}
