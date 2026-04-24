import Foundation
import OSLog

@Observable
@MainActor
final class FinForgotPasswordViewModel {
    var email: String = ""
    var confirmationMessage: String?
    var errorMessage: String?
    private(set) var isLoading: Bool = false

    private let resetUseCase: any ResetPasswordUseCasing

    init(resetUseCase: any ResetPasswordUseCasing) {
        self.resetUseCase = resetUseCase
    }

    func resetPassword() async {
        do {
            try AuthValidator.validateEmail(email)
            isLoading = true
            defer { isLoading = false }
            try await resetUseCase.execute(email: email)
            confirmationMessage = "Reset link sent to \(email)"
            errorMessage = nil
        } catch {
            Logger.app.error("Password reset failed: \(error)")
            errorMessage = error.localizedDescription
        }
    }

    func validateForOtp() -> Bool {
        do {
            try AuthValidator.validateEmail(email)
            errorMessage = nil
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}
