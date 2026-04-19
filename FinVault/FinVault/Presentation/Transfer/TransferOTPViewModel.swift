import Observation
import Foundation

@Observable
@MainActor
final class TransferOTPViewModel {
    private(set) var challenge: OTPChallenge
    var entered: String = ""
    private(set) var error: VaultError?
    private(set) var issuedAt: Date

    var onVerified: (() -> Void)?
    private let otp: any OTPUseCasing

    init(otp: any OTPUseCasing) {
        self.otp = otp
        let challenge = otp.issue()
        self.challenge = challenge
        self.issuedAt = challenge.issuedAt
    }

    var hintCode: String { challenge.code }

    func resend() {
        let new = otp.issue()
        challenge = new
        issuedAt = new.issuedAt
        entered = ""
        error = nil
    }

    func verify() {
        do {
            try otp.verify(entered: entered, against: challenge)
            error = nil
            Haptics.success()
            onVerified?()
        } catch let vaultError as VaultError {
            error = vaultError
            Haptics.error()
        } catch {
            self.error = .validation(.unknown)
        }
    }
}
