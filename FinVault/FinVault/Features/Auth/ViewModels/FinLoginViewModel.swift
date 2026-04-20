//
//  FinLoginViewModel.swift
//  ReferenceiOSProject
//
//  Created by Ajay Girolkar on 02/10/26.
//

import Foundation

@MainActor
final class FinLoginViewModel: ObservableObject {
    @Published var email: String = ""
    @Published var password: String = ""
    @Published var rememberMe: Bool = false
    @Published var errorMessage: String?
    @Published private(set) var isLoading: Bool = false

    private let signInUseCase: SignInUseCase
    private let sessionStore: AuthSessionStore
    private let tokenProvider: TokenProvider
    private let accountStore: AuthAccountStore
    private let socialAuthService: SocialAuthServicing

    init(signInUseCase: SignInUseCase, sessionStore: AuthSessionStore, tokenProvider: TokenProvider, accountStore: AuthAccountStore, socialAuthService: SocialAuthServicing) {
        self.signInUseCase = signInUseCase
        self.sessionStore = sessionStore
        self.tokenProvider = tokenProvider
        self.accountStore = accountStore
        self.socialAuthService = socialAuthService
    }

    func signIn() async {
        do {
            try AuthValidator.validateEmail(email)
            try AuthValidator.validatePassword(password)

            isLoading = true
            defer { isLoading = false }

            let (user, tokens) = try await signInUseCase.execute(email: email, password: password)
            if rememberMe {
                try await tokenProvider.store(accessToken: tokens.accessToken, refreshToken: tokens.refreshToken)
            }
            try await accountStore.save(user: user)
            sessionStore.update(user: user)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func validateForOtp() -> Bool {
        do {
            try AuthValidator.validateEmail(email)
            try AuthValidator.validatePassword(password)
            errorMessage = nil
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func signInWithGoogle() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let result = try await socialAuthService.signInWithGoogle()
            let firebaseUser = result.user
            let profile = UserProfile(id: UUID(), name: firebaseUser.displayName ?? "FinTrack User", email: firebaseUser.email ?? "")
            try await accountStore.save(user: profile)
            sessionStore.update(user: profile)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func signInWithApple() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let result = try await socialAuthService.signInWithApple()
            let firebaseUser = result.user
            let profile = UserProfile(id: UUID(), name: firebaseUser.displayName ?? "FinTrack User", email: firebaseUser.email ?? "")
            try await accountStore.save(user: profile)
            sessionStore.update(user: profile)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
