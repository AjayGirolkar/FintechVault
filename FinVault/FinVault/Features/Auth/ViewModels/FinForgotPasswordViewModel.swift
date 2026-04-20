//
//  FinForgotPasswordViewModel.swift
//  ReferenceiOSProject
//
//  Created by Ajay Girolkar on 02/10/26.
//

import Foundation

@MainActor
final class FinForgotPasswordViewModel: ObservableObject {
    @Published var email: String = ""
    @Published var confirmationMessage: String?
    @Published var errorMessage: String?
    @Published private(set) var isLoading: Bool = false

    private let resetUseCase: ResetPasswordUseCase

    init(resetUseCase: ResetPasswordUseCase) {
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
