//
//  FinForgotPasswordView.swift
//  ReferenceiOSProject
//
//  Created by Ajay Girolkar on 02/10/26.
//

import SwiftUI

struct FinForgotPasswordView: View {
    @StateObject var viewModel: FinForgotPasswordViewModel
    @State private var showOtpFlow = false
    @State private var otpViewModel: FinOtpRequestViewModel?

    var body: some View {
        ScrollView {
            VStack(spacing: FinSpacing.lg) {
                VStack(spacing: FinSpacing.sm) {
                    Image(systemName: "questionmark.circle")
                        .font(.system(size: 42))
                        .foregroundColor(FinColors.textPrimary)

                    Text("Forgot Password?")
                        .font(FinTypography.sectionTitle())

                    Text("Please enter the email address associated with your account.")
                        .font(FinTypography.body())
                        .foregroundColor(FinColors.textSecondary)
                        .multilineTextAlignment(.center)
                }

                FinTextField(title: "Enter your email address", text: $viewModel.email)

                if let confirmation = viewModel.confirmationMessage {
                    Text(confirmation)
                        .font(FinTypography.caption())
                        .foregroundColor(FinColors.textPrimary)
                }

                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(FinTypography.caption())
                        .foregroundColor(FinColors.textPrimary)
                }

                FinPrimaryButton(title: "Continue with OTP") {
                    if viewModel.validateForOtp() {
                        let otpVM = viewModelFactory.makeOtpRequest(
                            context: .reset(email: viewModel.email)
                        )
                        otpVM.email = viewModel.email
                        otpViewModel = otpVM
                        showOtpFlow = true
                    }
                }
                .disabled(viewModel.isLoading)

                NavigationLink(isActive: $showOtpFlow) {
                    FinOtpRequestView(viewModel: otpViewModel ?? viewModelFactory.makeOtpRequest())
                } label: {
                    EmptyView()
                }

                Spacer(minLength: FinSpacing.xl)
            }
            .padding(FinSpacing.lg)
        }
        .background(FinColors.background)
        .navigationTitle("Forgot")
    }

    private var viewModelFactory: AuthViewModelFactory {
        AuthViewModelFactory(container: AppContainer.shared)
    }
}
