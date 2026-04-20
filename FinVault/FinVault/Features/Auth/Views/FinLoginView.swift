//
//  FinLoginView.swift
//  ReferenceiOSProject
//
//  Created by Ajay Girolkar on 02/10/26.
//

import SwiftUI

struct FinLoginView: View {
    @StateObject var viewModel: FinLoginViewModel
    @State private var showOtpFlow = false
    @State private var otpViewModel: FinOtpRequestViewModel?

    var body: some View {
        ScrollView {
            VStack(spacing: FinSpacing.lg) {
                VStack(alignment: .leading, spacing: FinSpacing.sm) {
                    Text("Login")
                        .font(FinTypography.title())
                    Text("Please login to your account")
                        .font(FinTypography.body())
                        .foregroundColor(FinColors.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                FinTextField(title: "E-mail Address", text: $viewModel.email)
                SecureField("Password", text: $viewModel.password)
                    .font(FinTypography.body())
                    .padding(FinSpacing.md)
                    .background(FinColors.card)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                HStack {
                    Toggle("Remember me", isOn: $viewModel.rememberMe)
                        .toggleStyle(SwitchToggleStyle(tint: FinColors.textPrimary))
                    Spacer()
                    NavigationLink("Forgot password?") {
                        FinForgotPasswordView(viewModel: viewModelFactory.makeForgotPassword())
                    }
                    .font(FinTypography.caption())
                }

                if let errorMessage = viewModel.errorMessage {
                    Text(errorMessage)
                        .font(FinTypography.caption())
                        .foregroundColor(FinColors.textPrimary)
                }

                FinPrimaryButton(title: "Continue with OTP") {
                    if viewModel.validateForOtp() {
                        let otpVM = viewModelFactory.makeOtpRequest(
                            context: .login(email: viewModel.email, password: viewModel.password, rememberMe: viewModel.rememberMe)
                        )
                        otpVM.email = viewModel.email
                        otpViewModel = otpVM
                        showOtpFlow = true
                    }
                }
                .disabled(viewModel.isLoading)

                FinSecondaryButton(title: "Mock Login") {
                    if viewModel.email.isEmpty { viewModel.email = "demo@fintrack.com" }
                    if viewModel.password.isEmpty { viewModel.password = "password123" }
                    viewModel.rememberMe = true
                    Task { await viewModel.signIn() }
                }
                .disabled(viewModel.isLoading)

                NavigationLink(isActive: $showOtpFlow) {
                    FinOtpRequestView(viewModel: otpViewModel ?? viewModelFactory.makeOtpRequest())
                } label: {
                    EmptyView()
                }

                Divider().padding(.vertical, FinSpacing.xs)

                VStack(spacing: FinSpacing.sm) {
                    FinSocialButton(title: "Continue with Google", systemImage: "g.circle") {
                        Task { await viewModel.signInWithGoogle() }
                    }
                    FinSocialButton(title: "Continue with Apple", systemImage: "apple.logo") {
                        Task { await viewModel.signInWithApple() }
                    }
                    FinSocialButton(title: "Continue with Microsoft", systemImage: "m.circle") {}
                }

                NavigationLink("Don’t have an account? Sign up") {
                    FinSignupView(viewModel: viewModelFactory.makeSignup())
                }
                .font(FinTypography.caption())

                Spacer(minLength: FinSpacing.xl)
            }
            .padding(FinSpacing.lg)
        }
        .background(FinColors.background)
    }

    private var viewModelFactory: AuthViewModelFactory {
        AuthViewModelFactory(container: AppContainer.shared)
    }
}
