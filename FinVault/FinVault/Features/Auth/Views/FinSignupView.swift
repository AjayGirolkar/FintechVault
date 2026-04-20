//
//  FinSignupView.swift
//  ReferenceiOSProject
//
//  Created by Ajay Girolkar on 02/10/26.
//

import SwiftUI

struct FinSignupView: View {
    @StateObject var viewModel: FinSignupViewModel
    @State private var agreeTerms = false
    @State private var showOtpFlow = false
    @State private var otpViewModel: FinOtpRequestViewModel?

    var body: some View {
        ScrollView {
            VStack(spacing: FinSpacing.lg) {
                VStack(alignment: .leading, spacing: FinSpacing.sm) {
                    Text("Sign up")
                        .font(FinTypography.title())
                    Text("Let’s keep it quick, just 2 steps and you’re in")
                        .font(FinTypography.body())
                        .foregroundColor(FinColors.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                FinTextField(title: "Full Name", text: $viewModel.name)
                FinTextField(title: "E-mail Address", text: $viewModel.email)
                SecureField("Password", text: $viewModel.password)
                    .font(FinTypography.body())
                    .padding(FinSpacing.md)
                    .background(FinColors.card)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                Toggle("I agree with terms and conditions", isOn: $agreeTerms)
                    .toggleStyle(SwitchToggleStyle(tint: FinColors.textPrimary))

                if let errorMessage = viewModel.errorMessage {
                    Text(errorMessage)
                        .font(FinTypography.caption())
                        .foregroundColor(FinColors.textPrimary)
                }

                FinPrimaryButton(title: "Verify with OTP") {
                    guard agreeTerms else { return }
                    if viewModel.prepareForOtp() {
                        let otpVM = viewModelFactory.makeOtpRequest(
                            context: .signup(name: viewModel.name, email: viewModel.email, password: viewModel.password)
                        )
                        otpVM.email = viewModel.email
                        otpViewModel = otpVM
                        showOtpFlow = true
                    }
                }
                .disabled(viewModel.isLoading || !agreeTerms)

                Divider().padding(.vertical, FinSpacing.xs)

                VStack(spacing: FinSpacing.sm) {
                    FinSocialButton(title: "Continue with Google", systemImage: "g.circle") {}
                    FinSocialButton(title: "Continue with Apple", systemImage: "apple.logo") {}
                }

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
        .navigationTitle("Register")
    }

    private var viewModelFactory: AuthViewModelFactory {
        AuthViewModelFactory(container: AppContainer.shared)
    }
}
