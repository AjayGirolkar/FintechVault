import Foundation

enum VaultError: LocalizedError, Equatable {
    case biometric(BiometricFailure)
    case keychain(KeychainFailure)
    case crypto(CryptoFailure)
    case attestation(AttestationFailure)
    case network(NetworkFailure)
    case validation(ValidationFailure)
    case transfer(TransferFailure)

    var errorDescription: String? {
        switch self {
        case .biometric(let failure):   return failure.userMessage
        case .keychain(let failure):    return failure.userMessage
        case .crypto(let failure):      return failure.userMessage
        case .attestation(let failure): return failure.userMessage
        case .network(let failure):     return failure.userMessage
        case .validation(let failure):  return failure.userMessage
        case .transfer(let failure):    return failure.userMessage
        }
    }

    var failureReason: String? {
        switch self {
        case .biometric(let failure):   return failure.technicalReason
        case .keychain(let failure):    return failure.technicalReason
        case .crypto(let failure):      return failure.technicalReason
        case .attestation(let failure): return failure.technicalReason
        case .network(let failure):     return failure.technicalReason
        case .validation(let failure):  return failure.technicalReason
        case .transfer(let failure):    return failure.technicalReason
        }
    }
}

enum BiometricFailure: Equatable {
    case notAvailable
    case notEnrolled
    case lockedOut
    case userCancelled
    case authenticationFailed
    case systemCancel
    case unknown(code: Int)

    var userMessage: String {
        switch self {
        case .notAvailable:         return "Biometric authentication isn't available on this device."
        case .notEnrolled:          return "Set up Face ID or Touch ID in Settings to continue."
        case .lockedOut:            return "Biometrics locked. Use your device passcode to unlock."
        case .userCancelled:        return "Authentication cancelled."
        case .authenticationFailed: return "Authentication failed. Try again."
        case .systemCancel:         return "Authentication was interrupted. Try again."
        case .unknown:              return "Something went wrong during authentication."
        }
    }

    var technicalReason: String {
        switch self {
        case .notAvailable:         return "LAContext.canEvaluatePolicy returned false"
        case .notEnrolled:          return "LAError.biometryNotEnrolled"
        case .lockedOut:            return "LAError.biometryLockout"
        case .userCancelled:        return "LAError.userCancel"
        case .authenticationFailed: return "LAError.authenticationFailed"
        case .systemCancel:         return "LAError.systemCancel"
        case .unknown(let code):    return "LAError code \(code)"
        }
    }
}

enum KeychainFailure: Equatable {
    case itemNotFound
    case duplicate
    case authFailed
    case interactionNotAllowed
    case unhandled(status: Int32)

    var userMessage: String {
        switch self {
        case .itemNotFound:          return "Secure item not found."
        case .duplicate:              return "Secure item already exists."
        case .authFailed:             return "Authentication required to access secure data."
        case .interactionNotAllowed:  return "Device must be unlocked to access secure data."
        case .unhandled:              return "A secure-storage error occurred."
        }
    }

    var technicalReason: String {
        switch self {
        case .itemNotFound:          return "errSecItemNotFound"
        case .duplicate:              return "errSecDuplicateItem"
        case .authFailed:             return "errSecAuthFailed"
        case .interactionNotAllowed:  return "errSecInteractionNotAllowed"
        case .unhandled(let status):  return "OSStatus \(status)"
        }
    }
}

enum CryptoFailure: Equatable {
    case authenticationFailed
    case invalidCiphertext
    case keyGenerationFailed
    case keyMissing

    var userMessage: String {
        switch self {
        case .authenticationFailed: return "Data integrity check failed."
        case .invalidCiphertext:    return "Stored data is malformed."
        case .keyGenerationFailed:  return "Could not generate encryption key."
        case .keyMissing:           return "Encryption key is unavailable."
        }
    }

    var technicalReason: String {
        switch self {
        case .authenticationFailed: return "AES-GCM tag verification failed"
        case .invalidCiphertext:    return "Ciphertext shorter than nonce+tag"
        case .keyGenerationFailed:  return "SymmetricKey init failed"
        case .keyMissing:           return "No key in Keychain under requested ACL"
        }
    }
}

enum AttestationFailure: Equatable {
    case unsupported
    case keyGenerationFailed
    case attestationRejected
    case assertionFailed

    var userMessage: String {
        switch self {
        case .unsupported:          return "Device attestation isn't supported here."
        case .keyGenerationFailed:  return "Could not create device attestation key."
        case .attestationRejected:  return "Device attestation was rejected."
        case .assertionFailed:      return "Device assertion failed for this request."
        }
    }

    var technicalReason: String {
        switch self {
        case .unsupported:          return "DCAppAttestService.isSupported == false"
        case .keyGenerationFailed:  return "generateKey returned error"
        case .attestationRejected:  return "Verifier rejected attestation object"
        case .assertionFailed:      return "generateAssertion returned error"
        }
    }
}

enum NetworkFailure: Equatable {
    case offline
    case timeout
    case pinningFailed
    case serverError(status: Int)
    case decodingFailed
    case unknown

    var userMessage: String {
        switch self {
        case .offline:        return "No internet connection."
        case .timeout:        return "The request timed out."
        case .pinningFailed:  return "Secure connection could not be verified."
        case .serverError:    return "The server returned an error."
        case .decodingFailed: return "Received unexpected data from the server."
        case .unknown:        return "A network error occurred."
        }
    }

    var technicalReason: String {
        switch self {
        case .offline:              return "NSURLErrorNotConnectedToInternet"
        case .timeout:              return "NSURLErrorTimedOut"
        case .pinningFailed:        return "SPKI pin mismatch"
        case .serverError(let s):   return "HTTP \(s)"
        case .decodingFailed:       return "JSONDecoder threw"
        case .unknown:              return "Unmapped URLSession error"
        }
    }
}

enum ValidationFailure: Equatable {
    case sameSourceAndDestination
    case amountNonPositive
    case amountExceedsBalance
    case memoTooLong
    case otpExpired
    case otpMismatch
    case unknown

    var userMessage: String {
        switch self {
        case .sameSourceAndDestination: return "Choose a different destination account."
        case .amountNonPositive:        return "Enter an amount greater than zero."
        case .amountExceedsBalance:     return "Amount exceeds available balance."
        case .memoTooLong:              return "Memo is too long."
        case .otpExpired:               return "The verification code expired. Request a new one."
        case .otpMismatch:              return "Incorrect verification code."
        case .unknown:                  return "Something went wrong."
        }
    }

    var technicalReason: String {
        switch self {
        case .sameSourceAndDestination: return "source.id == destination.id"
        case .amountNonPositive:        return "amount <= 0"
        case .amountExceedsBalance:     return "amount > source.balance"
        case .memoTooLong:              return "memo.count > 80"
        case .otpExpired:               return "issuedAt + ttl < now"
        case .otpMismatch:              return "entered != expected"
        case .unknown:                  return "Unmapped failure"
        }
    }
}

enum TransferFailure: Equatable {
    case reauthRequired
    case persistFailed
    case auditLogFailed

    var userMessage: String {
        switch self {
        case .reauthRequired:  return "Please re-authenticate to complete this transfer."
        case .persistFailed:   return "Couldn't save the transfer."
        case .auditLogFailed:  return "Couldn't record the transfer in the audit log."
        }
    }

    var technicalReason: String {
        switch self {
        case .reauthRequired:  return "Biometric re-auth failed or skipped"
        case .persistFailed:   return "SecureStoreActor.save threw"
        case .auditLogFailed:  return "AuditLogRepository.append threw"
        }
    }
}
