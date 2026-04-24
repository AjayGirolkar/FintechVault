import Foundation
import OSLog

enum OtpChannel: String, CaseIterable, Identifiable {
    case sms
    case email

    var id: String { rawValue }
}

@Observable
@MainActor
final class FinOtpRequestViewModel {
    var channel: OtpChannel = .sms
    var email: String = ""
    var phoneNumber: String = ""
    var errorMessage: String?
    private(set) var isLoading: Bool = false
    private(set) var verificationID: String?

    private let phoneAuthService: any PhoneAuthServicing
    private let emailLinkAuthService: any EmailLinkAuthServicing
    private let sessionStore: AuthSessionStore
    var pendingContext: AuthSessionStore.PendingOtpContext?

    init(
        phoneAuthService: any PhoneAuthServicing,
        emailLinkAuthService: any EmailLinkAuthServicing,
        sessionStore: AuthSessionStore
    ) {
        self.phoneAuthService = phoneAuthService
        self.emailLinkAuthService = emailLinkAuthService
        self.sessionStore = sessionStore
    }

    func sendOtp() async -> Bool {
        do {
            isLoading = true
            defer { isLoading = false }

            if let pendingContext {
                sessionStore.pendingOtpContext = pendingContext
            }

            switch channel {
            case .sms:
                let trimmed = phoneNumber.trimmingCharacters(in: .whitespacesAndNewlines)
                guard trimmed.hasPrefix("+"), trimmed.count >= 8 else {
                    throw AuthValidationError.invalidPhone
                }
                verificationID = try await phoneAuthService.sendCode(to: phoneNumber)
                errorMessage = nil
                return true
            case .email:
                try AuthValidator.validateEmail(email)
                try await emailLinkAuthService.sendLink(to: email)
                sessionStore.pendingEmailLink = email
                verificationID = nil
                errorMessage = nil
                return true
            }
        } catch {
            Logger.app.error("OTP send failed: \(error)")
            errorMessage = error.localizedDescription
            return false
        }
    }
}

@Observable
@MainActor
final class FinOtpVerifyViewModel {
    var code: String = ""
    var timeRemaining: Int = 49
    var errorMessage: String?
    var successMessage: String?
    private(set) var isLoading: Bool = false

    private let sessionStore: AuthSessionStore
    private let tokenProvider: any TokenProviding
    private let accountStore: any AuthUserStoreing
    private let phoneAuthService: any PhoneAuthServicing
    private let signInUseCase: any SignInUseCasing
    private let signUpUseCase: any SignUpUseCasing
    private let resetPasswordUseCase: any ResetPasswordUseCasing
    private let onAuthenticated: () -> Void

    init(
        sessionStore: AuthSessionStore,
        tokenProvider: any TokenProviding,
        accountStore: any AuthUserStoreing,
        phoneAuthService: any PhoneAuthServicing,
        signInUseCase: any SignInUseCasing,
        signUpUseCase: any SignUpUseCasing,
        resetPasswordUseCase: any ResetPasswordUseCasing,
        onAuthenticated: @escaping () -> Void
    ) {
        self.sessionStore = sessionStore
        self.tokenProvider = tokenProvider
        self.accountStore = accountStore
        self.phoneAuthService = phoneAuthService
        self.signInUseCase = signInUseCase
        self.signUpUseCase = signUpUseCase
        self.resetPasswordUseCase = resetPasswordUseCase
        self.onAuthenticated = onAuthenticated
    }

    func startTimer() {
        Task {
            timeRemaining = 49
            while timeRemaining > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                timeRemaining -= 1
            }
        }
    }

    func verifySms(verificationID: String) async {
        isLoading = true
        defer { isLoading = false }
        do {
            let user = try await phoneAuthService.verify(verificationID: verificationID, code: code)
            try await completeOtpFlow(verifiedUser: user)
            errorMessage = nil
        } catch {
            Logger.app.error("OTP verify failed: \(error)")
            errorMessage = error.localizedDescription
        }
    }

    private func completeOtpFlow(verifiedUser: AuthUser) async throws {
        guard let context = sessionStore.pendingOtpContext else {
            throw AuthValidationError.invalidEmail
        }

        switch context {
        case .login(let email, let password, let rememberMe):
            let (user, tokens) = try await signInUseCase.execute(email: email, password: password)
            if rememberMe {
                try await tokenProvider.store(accessToken: tokens.accessToken, refreshToken: tokens.refreshToken)
            }
            try await accountStore.save(user: user)
            sessionStore.update(user: user)
            sessionStore.clearPendingOtpContext()
            onAuthenticated()

        case .signup(let name, let email, let password):
            let (user, tokens) = try await signUpUseCase.execute(name: name, email: email, password: password)
            try await tokenProvider.store(accessToken: tokens.accessToken, refreshToken: tokens.refreshToken)
            try await accountStore.save(user: user)
            sessionStore.update(user: user)
            sessionStore.clearPendingOtpContext()
            onAuthenticated()

        case .reset(let email):
            try await resetPasswordUseCase.execute(email: email)
            successMessage = "Reset link sent to \(email)"
            sessionStore.clearPendingOtpContext()
        }
    }
}
