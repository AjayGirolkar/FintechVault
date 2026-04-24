import Foundation
import OSLog

@Observable
@MainActor
final class FinLoginViewModel {
    var email: String = ""
    var password: String = ""
    var rememberMe: Bool = false
    var errorMessage: String?
    private(set) var isLoading: Bool = false

    private let signInUseCase: any SignInUseCasing
    private let sessionStore: AuthSessionStore
    private let tokenProvider: any TokenProviding
    private let accountStore: any AuthUserStoreing
    private let socialAuthService: any SocialAuthServicing
    private let onAuthenticated: () -> Void

    init(
        signInUseCase: any SignInUseCasing,
        sessionStore: AuthSessionStore,
        tokenProvider: any TokenProviding,
        accountStore: any AuthUserStoreing,
        socialAuthService: any SocialAuthServicing,
        onAuthenticated: @escaping () -> Void
    ) {
        self.signInUseCase = signInUseCase
        self.sessionStore = sessionStore
        self.tokenProvider = tokenProvider
        self.accountStore = accountStore
        self.socialAuthService = socialAuthService
        self.onAuthenticated = onAuthenticated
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
            onAuthenticated()
        } catch {
            Logger.app.error("Sign in failed: \(error)")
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
