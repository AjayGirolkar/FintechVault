//
//  FinSignupViewModel.swift
//  ReferenceiOSProject
//
//  Created by Ajay Girolkar on 02/10/26.
//

import Foundation

@MainActor
final class FinSignupViewModel: ObservableObject {
    @Published var name: String = ""
    @Published var email: String = ""
    @Published var password: String = ""
    @Published var errorMessage: String?
    @Published private(set) var isLoading: Bool = false

    private let signUpUseCase: SignUpUseCase
    private let sessionStore: AuthSessionStore
    private let tokenProvider: TokenProvider
    private let accountStore: AuthAccountStore

    init(signUpUseCase: SignUpUseCase, sessionStore: AuthSessionStore, tokenProvider: TokenProvider, accountStore: AuthAccountStore) {
        self.signUpUseCase = signUpUseCase
        self.sessionStore = sessionStore
        self.tokenProvider = tokenProvider
        self.accountStore = accountStore
    }

    func signUp() async {
        do {
            try AuthValidator.validateName(name)
            try AuthValidator.validateEmail(email)
            try AuthValidator.validatePassword(password)

            isLoading = true
            defer { isLoading = false }

            let (user, tokens) = try await signUpUseCase.execute(name: name, email: email, password: password)
            try await tokenProvider.store(accessToken: tokens.accessToken, refreshToken: tokens.refreshToken)
            try await accountStore.save(user: user)
            sessionStore.update(user: user)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func prepareForOtp() -> Bool {
        do {
            try AuthValidator.validateName(name)
            try AuthValidator.validateEmail(email)
            try AuthValidator.validatePassword(password)
            sessionStore.pendingSignup = AuthSessionStore.PendingSignup(name: name, email: email, password: password)
            errorMessage = nil
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}
