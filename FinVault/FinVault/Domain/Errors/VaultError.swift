import Foundation

enum VaultError: LocalizedError, Equatable {
    case biometric(BiometricFailure)
    case keychain(KeychainFailure)
    case crypto(CryptoFailure)
    case attestation(AttestationFailure)
    case network(NetworkFailure)
    case validation(ValidationFailure)
    case transfer(TransferFailure)
    case wealth(WealthFailure)
    case accounts(AccountsFailure)
    case payment(PaymentFailure)
    case bill(BillFailure)
    case recharge(RechargeFailure)
    case travel(TravelFailure)
    case ai(AIFailure)

    var errorDescription: String? {
        switch self {
        case .biometric(let f):   return f.userMessage
        case .keychain(let f):    return f.userMessage
        case .crypto(let f):      return f.userMessage
        case .attestation(let f): return f.userMessage
        case .network(let f):     return f.userMessage
        case .validation(let f):  return f.userMessage
        case .transfer(let f):    return f.userMessage
        case .wealth(let f):      return f.userMessage
        case .accounts(let f):    return f.userMessage
        case .payment(let f):     return f.userMessage
        case .bill(let f):        return f.userMessage
        case .recharge(let f):    return f.userMessage
        case .travel(let f):      return f.userMessage
        case .ai(let f):          return f.userMessage
        }
    }

    var failureReason: String? {
        switch self {
        case .biometric(let f):   return f.technicalReason
        case .keychain(let f):    return f.technicalReason
        case .crypto(let f):      return f.technicalReason
        case .attestation(let f): return f.technicalReason
        case .network(let f):     return f.technicalReason
        case .validation(let f):  return f.technicalReason
        case .transfer(let f):    return f.technicalReason
        case .wealth(let f):      return f.technicalReason
        case .accounts(let f):    return f.technicalReason
        case .payment(let f):     return f.technicalReason
        case .bill(let f):        return f.technicalReason
        case .recharge(let f):    return f.technicalReason
        case .travel(let f):      return f.technicalReason
        case .ai(let f):          return f.technicalReason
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
    case missingField
    case unknown

    var userMessage: String {
        switch self {
        case .sameSourceAndDestination: return "Choose a different destination account."
        case .amountNonPositive:        return "Enter an amount greater than zero."
        case .amountExceedsBalance:     return "Amount exceeds available balance."
        case .memoTooLong:              return "Memo is too long."
        case .otpExpired:               return "The verification code expired. Request a new one."
        case .otpMismatch:              return "Incorrect verification code."
        case .missingField:             return "Please fill in all required fields."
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
        case .missingField:             return "Required form field is empty"
        case .unknown:                  return "Unmapped failure"
        }
    }
}

enum WealthFailure: Equatable {
    case portfolioLoadFailed
    case holdingNotFound
    case sipActionFailed
    case goalSaveFailed
    case linkingCancelled

    var userMessage: String {
        switch self {
        case .portfolioLoadFailed: return "Could not load your portfolio. Try again."
        case .holdingNotFound:     return "Holding not found."
        case .sipActionFailed:     return "SIP action could not be completed."
        case .goalSaveFailed:      return "Could not save your goal."
        case .linkingCancelled:    return "Account linking cancelled."
        }
    }

    var technicalReason: String {
        switch self {
        case .portfolioLoadFailed: return "PortfolioRepository.fetchSnapshot threw"
        case .holdingNotFound:     return "HoldingsRepository.fetchDetail returned nil"
        case .sipActionFailed:     return "SIPsRepository.updateStatus threw"
        case .goalSaveFailed:      return "GoalsRepository.upsert threw"
        case .linkingCancelled:    return "User cancelled biometric during link flow"
        }
    }
}

enum AccountsFailure: Equatable {
    case cardNotFound
    case mandateNotFound
    case panRevealFailed
    case mandateCreateFailed
    case mandateRevokeFailed

    var userMessage: String {
        switch self {
        case .cardNotFound:          return "Card not found."
        case .mandateNotFound:       return "Mandate not found."
        case .panRevealFailed:       return "Could not reveal card number. Try again."
        case .mandateCreateFailed:   return "Could not create autopay mandate."
        case .mandateRevokeFailed:   return "Could not revoke autopay mandate."
        }
    }

    var technicalReason: String {
        switch self {
        case .cardNotFound:          return "CardsRepository.fetchDetail returned nil"
        case .mandateNotFound:       return "MandatesRepository.fetchDetail returned nil"
        case .panRevealFailed:       return "CardsRepository.fetchPAN threw"
        case .mandateCreateFailed:   return "MandatesRepository.create threw"
        case .mandateRevokeFailed:   return "MandatesRepository.revoke threw"
        }
    }
}

enum PaymentFailure: Equatable {
    case invalidQRPayload
    case qrAmountExceedsLimit
    case staleQR
    case vpaNotResolvable
    case dailyLimitExceeded
    case insufficientBalance
    case reauthRequired
    case persistFailed

    var userMessage: String {
        switch self {
        case .invalidQRPayload:      return "This QR code is not a valid UPI payment code."
        case .qrAmountExceedsLimit:  return "This QR amount exceeds your payment limit."
        case .staleQR:               return "This QR may be stale. Proceed with caution."
        case .vpaNotResolvable:      return "This UPI ID could not be verified."
        case .dailyLimitExceeded:    return "Daily payment limit reached. Change limit in Profile → Payments."
        case .insufficientBalance:   return "Insufficient balance in the selected account."
        case .reauthRequired:        return "Please re-authenticate to complete this payment."
        case .persistFailed:         return "Could not save the payment receipt."
        }
    }

    var technicalReason: String {
        switch self {
        case .invalidQRPayload:      return "UPI URL parse failed"
        case .qrAmountExceedsLimit:  return "amount > configured max"
        case .staleQR:               return "QR timestamp > 5 minutes"
        case .vpaNotResolvable:      return "VPA lookup returned nil"
        case .dailyLimitExceeded:    return "cumulative > dailyLimit"
        case .insufficientBalance:   return "amount > account.balance"
        case .reauthRequired:        return "Biometric re-auth failed or skipped"
        case .persistFailed:         return "SecureStoreActor.save threw"
        }
    }
}

enum BillFailure: Equatable {
    case billNotFound
    case fetchFailed
    case paymentFailed

    var userMessage: String {
        switch self {
        case .billNotFound:   return "Bill details not found."
        case .fetchFailed:    return "Could not fetch bill details. Try again."
        case .paymentFailed:  return "Bill payment could not be completed."
        }
    }

    var technicalReason: String {
        switch self {
        case .billNotFound:   return "BillersRepository.fetch returned nil"
        case .fetchFailed:    return "BillersRepository.fetchBill threw"
        case .paymentFailed:  return "PaymentsRepository.payBill threw"
        }
    }
}

enum RechargeFailure: Equatable {
    case operatorNotDetected
    case plansLoadFailed
    case rechargeFailed

    var userMessage: String {
        switch self {
        case .operatorNotDetected: return "Could not detect operator for this number."
        case .plansLoadFailed:     return "Could not load recharge plans. Try again."
        case .rechargeFailed:      return "Recharge could not be completed."
        }
    }

    var technicalReason: String {
        switch self {
        case .operatorNotDetected: return "No prefix match in operator table"
        case .plansLoadFailed:     return "OperatorsRepository.plans threw"
        case .rechargeFailed:      return "PaymentsRepository.recharge threw"
        }
    }
}

enum TravelFailure: Equatable {
    case noTrainsFound
    case noFlightsFound
    case bookingFailed
    case bookingConflict

    var userMessage: String {
        switch self {
        case .noTrainsFound:  return "No trains found on this route for this date. Try nearby dates."
        case .noFlightsFound: return "No flights found. Try another date."
        case .bookingFailed:  return "Booking could not be completed. Try again."
        case .bookingConflict: return "This booking is no longer available."
        }
    }

    var technicalReason: String {
        switch self {
        case .noTrainsFound:   return "TrainsRepository.search returned empty"
        case .noFlightsFound:  return "FlightsRepository.search returned empty"
        case .bookingFailed:   return "BookingsRepository.book threw"
        case .bookingConflict: return "Booking returned conflict status"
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

enum AIFailure: Equatable {
    case apiKeyMissing
    case rateLimited
    case contextTooLong
    case providerUnavailable
    case streamFailed

    var userMessage: String {
        switch self {
        case .apiKeyMissing:        return "AI assistant is not configured."
        case .rateLimited:          return "AI assistant is busy. Please wait a moment."
        case .contextTooLong:       return "Conversation too long. Resetting history."
        case .providerUnavailable:  return "AI assistant is temporarily unavailable."
        case .streamFailed:         return "AI response was interrupted. Try again."
        }
    }

    var technicalReason: String {
        switch self {
        case .apiKeyMissing:        return "No Claude API key in Keychain"
        case .rateLimited:          return "HTTP 429 from Anthropic"
        case .contextTooLong:       return "context_window_exceeded"
        case .providerUnavailable:  return "HTTP 5xx from Anthropic"
        case .streamFailed:         return "AsyncThrowingStream threw"
        }
    }
}
