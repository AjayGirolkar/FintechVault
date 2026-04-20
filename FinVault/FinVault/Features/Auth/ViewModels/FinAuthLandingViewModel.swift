//
//  FinAuthLandingViewModel.swift
//  ReferenceiOSProject
//
//  Created by Ajay Girolkar on 02/10/26.
//

import Foundation

@MainActor
final class FinAuthLandingViewModel: ObservableObject {
    @Published private(set) var errorMessage: String?
    @Published private(set) var isLoading: Bool = false

    private let socialAuthService: SocialAuthServicing
    private let sessionStore: AuthSessionStore
    private let accountStore: AuthAccountStore

    init(socialAuthService: SocialAuthServicing, sessionStore: AuthSessionStore, accountStore: AuthAccountStore) {
        self.socialAuthService = socialAuthService
        self.sessionStore = sessionStore
        self.accountStore = accountStore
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
