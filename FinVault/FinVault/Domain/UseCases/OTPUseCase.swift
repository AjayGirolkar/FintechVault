import Foundation

struct OTPChallenge: Sendable, Equatable {
    let code: String
    let issuedAt: Date
    let ttl: TimeInterval

    func isExpired(now: Date = Date()) -> Bool {
        now.timeIntervalSince(issuedAt) > ttl
    }
}

protocol OTPUseCasing: Sendable {
    func issue() -> OTPChallenge
    func verify(entered: String, against challenge: OTPChallenge) throws
}

struct OTPUseCase: OTPUseCasing {
    private static let ttl: TimeInterval = 120

    func issue() -> OTPChallenge {
        var bytes = [UInt8](repeating: 0, count: 4)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        let value = UInt32(bytes[0]) << 24 | UInt32(bytes[1]) << 16 | UInt32(bytes[2]) << 8 | UInt32(bytes[3])
        let six = String(format: "%06u", value % 1_000_000)
        return OTPChallenge(code: six, issuedAt: Date(), ttl: Self.ttl)
    }

    func verify(entered: String, against challenge: OTPChallenge) throws {
        if challenge.isExpired() {
            throw VaultError.validation(.otpExpired)
        }
        guard entered == challenge.code else {
            throw VaultError.validation(.otpMismatch)
        }
    }
}
