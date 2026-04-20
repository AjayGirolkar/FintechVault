//
//  FinOtpFlowViewModels.swift
//  ReferenceiOSProject
//
//  Created by Ajay Girolkar on 02/10/26.
//

import Foundation

enum OtpChannel: String, CaseIterable, Identifiable {
    case sms
    case email

    var id: String { rawValue }
}

@MainActor
final class FinOtpRequestViewModel: ObservableObject {
    @Published var channel: OtpChannel = .sms
    @Published var email: String = ""
    @Published var phoneNumber: String = ""
    @Published var errorMessage: String?
    @Published private(set) var isLoading: Bool = false
    @Published private(set) var verificationID: String?

    private let phoneAuthService: PhoneAuthServicing
    private let emailLinkAuthService: EmailLinkAuthServicing
    private let sessionStore: AuthSessionStore
    var pendingContext: AuthSessionStore.PendingOtpContext?

    init(phoneAuthService: PhoneAuthServicing, emailLinkAuthService: EmailLinkAuthServicing, sessionStore: AuthSessionStore) {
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
                guard trimmed.hasPrefix("+") && trimmed.count >= 8 else {
                    throw AuthValidationError.invalidPhone
                }
                if case .reset(let email) = sessionStore.pendingOtpContext, email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    throw AuthValidationError.invalidEmail
                }
                verificationID = try await phoneAuthService.sendCode(to: phoneNumber)
                errorMessage = nil
                return true
            case .email:
                try AuthValidator.validateEmail(email)
                try await emailLinkAuthService.sendLink(to: email)
                sessionStore.pendingEmailLink = email
                UserDefaults.standard.set(email, forKey: "fintrack.pendingEmail")
                verificationID = nil
                errorMessage = nil
                return true
            }
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}

@MainActor
final class FinOtpVerifyViewModel: ObservableObject {
    @Published var code: String = ""
    @Published var timeRemaining: Int = 49
    @Published var errorMessage: String?
    @Published var successMessage: String?
    @Published private(set) var isLoading: Bool = false

    private let sessionStore: AuthSessionStore
    private let tokenProvider: TokenProvider
    private let accountStore: AuthAccountStore
    private let phoneAuthService: PhoneAuthServicing
    private let signInUseCase: SignInUseCase
    private let signUpUseCase: SignUpUseCase
    private let resetPasswordUseCase: ResetPasswordUseCase

    init(
        sessionStore: AuthSessionStore,
        tokenProvider: TokenProvider,
        accountStore: AuthAccountStore,
        phoneAuthService: PhoneAuthServicing,
        signInUseCase: SignInUseCase,
        signUpUseCase: SignUpUseCase,
        resetPasswordUseCase: ResetPasswordUseCase
    ) {
        self.sessionStore = sessionStore
        self.tokenProvider = tokenProvider
        self.accountStore = accountStore
        self.phoneAuthService = phoneAuthService
        self.signInUseCase = signInUseCase
        self.signUpUseCase = signUpUseCase
        self.resetPasswordUseCase = resetPasswordUseCase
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
            let result = try await phoneAuthService.verify(verificationID: verificationID, code: code)
            let firebaseUser = result.user
            try await completeOtpFlow(
                verifiedEmail: firebaseUser.email,
                verifiedPhone: firebaseUser.phoneNumber
            )
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func completeEmailLinkFlow(verifiedEmail: String) async {
        isLoading = true
        defer { isLoading = false }
        do {
            try await completeOtpFlow(verifiedEmail: verifiedEmail, verifiedPhone: nil)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func completeOtpFlow(verifiedEmail: String?, verifiedPhone: String?) async throws {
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

        case .signup(let name, let email, let password):
            let (user, tokens) = try await signUpUseCase.execute(name: name, email: email, password: password)
            try await tokenProvider.store(accessToken: tokens.accessToken, refreshToken: tokens.refreshToken)
            try await accountStore.save(user: user)
            sessionStore.update(user: user)

        case .reset(let email):
            try await resetPasswordUseCase.execute(email: email)
            successMessage = "Reset link sent to \(email)"
        }

        if case .reset = context {
            return
        }

        if sessionStore.currentUser == nil {
            let fallbackEmail = verifiedEmail ?? ""
            let profile = UserProfile(id: UUID(), name: "FinTrack User", email: fallbackEmail.isEmpty ? (verifiedPhone ?? "") : fallbackEmail)
            try await accountStore.save(user: profile)
            sessionStore.update(user: profile)
        }

        sessionStore.clearPendingOtpContext()
    }
}
