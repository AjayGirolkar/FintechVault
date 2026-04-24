import Foundation
import OSLog

@Observable
@MainActor
final class FinSignupViewModel {
    var name: String = ""
    var email: String = ""
    var password: String = ""
    var errorMessage: String?
    private(set) var isLoading: Bool = false

    private let signUpUseCase: any SignUpUseCasing
    private let sessionStore: AuthSessionStore
    private let tokenProvider: any TokenProviding
    private let accountStore: any AuthUserStoreing
    private let onAuthenticated: () -> Void

    init(
        signUpUseCase: any SignUpUseCasing,
        sessionStore: AuthSessionStore,
        tokenProvider: any TokenProviding,
        accountStore: any AuthUserStoreing,
        onAuthenticated: @escaping () -> Void
    ) {
        self.signUpUseCase = signUpUseCase
        self.sessionStore = sessionStore
        self.tokenProvider = tokenProvider
        self.accountStore = accountStore
        self.onAuthenticated = onAuthenticated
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
            onAuthenticated()
        } catch {
            Logger.app.error("Sign up failed: \(error)")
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
