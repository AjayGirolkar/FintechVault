//
//  AuthViewModelFactory.swift
//  ReferenceiOSProject
//
//  Created by Ajay Girolkar on 02/10/26.
//

import Foundation

@MainActor
struct AuthViewModelFactory {
    let container: AppContainer

    func makeLogin() -> FinLoginViewModel {
        FinLoginViewModel(
            signInUseCase: container.signInUseCase,
            sessionStore: container.sessionStore,
            tokenProvider: container.tokenProvider,
            accountStore: container.accountStore,
            socialAuthService: container.socialAuthService
        )
    }

    func makeLanding() -> FinAuthLandingViewModel {
        FinAuthLandingViewModel(
            socialAuthService: container.socialAuthService,
            sessionStore: container.sessionStore,
            accountStore: container.accountStore
        )
    }

    func makeSignup() -> FinSignupViewModel {
        FinSignupViewModel(
            signUpUseCase: container.signUpUseCase,
            sessionStore: container.sessionStore,
            tokenProvider: container.tokenProvider,
            accountStore: container.accountStore
        )
    }

    func makeForgotPassword() -> FinForgotPasswordViewModel {
        FinForgotPasswordViewModel(resetUseCase: container.resetPasswordUseCase)
    }

    func makeOtpRequest(context: AuthSessionStore.PendingOtpContext? = nil) -> FinOtpRequestViewModel {
        let viewModel = FinOtpRequestViewModel(
            phoneAuthService: container.phoneAuthService,
            emailLinkAuthService: container.emailLinkAuthService,
            sessionStore: container.sessionStore
        )
        viewModel.pendingContext = context
        return viewModel
    }

    func makeOtpVerify() -> FinOtpVerifyViewModel {
        FinOtpVerifyViewModel(
            sessionStore: container.sessionStore,
            tokenProvider: container.tokenProvider,
            accountStore: container.accountStore,
            phoneAuthService: container.phoneAuthService,
            signInUseCase: container.signInUseCase,
            signUpUseCase: container.signUpUseCase,
            resetPasswordUseCase: container.resetPasswordUseCase
        )
    }
}
