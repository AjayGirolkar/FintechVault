import Foundation
import OSLog

@Observable
@MainActor
final class FinAuthLandingViewModel {
    private(set) var errorMessage: String?
    private(set) var isLoading: Bool = false

    private let socialAuthService: any SocialAuthServicing
    private let sessionStore: AuthSessionStore
    private let accountStore: any AuthUserStoreing
    private let onAuthenticated: () -> Void

    init(
        socialAuthService: any SocialAuthServicing,
        sessionStore: AuthSessionStore,
        accountStore: any AuthUserStoreing,
        onAuthenticated: @escaping () -> Void
    ) {
        self.socialAuthService = socialAuthService
        self.sessionStore = sessionStore
        self.accountStore = accountStore
        self.onAuthenticated = onAuthenticated
    }

    func signInWithGoogle() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let user = try await socialAuthService.signInWithGoogle()
            try await accountStore.save(user: user)
            sessionStore.update(user: user)
            errorMessage = nil
            onAuthenticated()
        } catch {
            Logger.app.error("Google sign-in failed: \(error)")
            errorMessage = error.localizedDescription
        }
    }

    func signInWithApple() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let user = try await socialAuthService.signInWithApple()
            try await accountStore.save(user: user)
            sessionStore.update(user: user)
            errorMessage = nil
            onAuthenticated()
        } catch {
            Logger.app.error("Apple sign-in failed: \(error)")
            errorMessage = error.localizedDescription
        }
    }
}
