import Foundation

@MainActor
struct AuthViewModelFactory {
    let container: AppContainer
    let onAuthenticated: () -> Void

    func makeLanding() -> FinAuthLandingViewModel {
        FinAuthLandingViewModel(
            socialAuthService: container.socialAuthService,
            sessionStore: container.authSessionStore,
            accountStore: container.authUserStore,
            onAuthenticated: onAuthenticated
        )
    }

    func makeLogin() -> FinLoginViewModel {
        FinLoginViewModel(
            signInUseCase: container.signInUseCase,
            sessionStore: container.authSessionStore,
            tokenProvider: container.tokenProvider,
            accountStore: container.authUserStore,
            socialAuthService: container.socialAuthService,
            onAuthenticated: onAuthenticated
        )
    }

    func makeSignup() -> FinSignupViewModel {
        FinSignupViewModel(
            signUpUseCase: container.signUpUseCase,
            sessionStore: container.authSessionStore,
            tokenProvider: container.tokenProvider,
            accountStore: container.authUserStore,
            onAuthenticated: onAuthenticated
        )
    }

    func makeForgotPassword() -> FinForgotPasswordViewModel {
        FinForgotPasswordViewModel(resetUseCase: container.resetPasswordUseCase)
    }

    func makeOtpRequest(context: AuthSessionStore.PendingOtpContext? = nil) -> FinOtpRequestViewModel {
        let vm = FinOtpRequestViewModel(
            phoneAuthService: container.phoneAuthService,
            emailLinkAuthService: container.emailLinkAuthService,
            sessionStore: container.authSessionStore
        )
        vm.pendingContext = context
        return vm
    }

    func makeOtpVerify() -> FinOtpVerifyViewModel {
        FinOtpVerifyViewModel(
            sessionStore: container.authSessionStore,
            tokenProvider: container.tokenProvider,
            accountStore: container.authUserStore,
            phoneAuthService: container.phoneAuthService,
            signInUseCase: container.signInUseCase,
            signUpUseCase: container.signUpUseCase,
            resetPasswordUseCase: container.resetPasswordUseCase,
            onAuthenticated: onAuthenticated
        )
    }
}
