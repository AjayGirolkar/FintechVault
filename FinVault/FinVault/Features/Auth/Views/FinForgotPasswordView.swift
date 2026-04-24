import SwiftUI

struct FinForgotPasswordView: View {
    @Bindable var viewModel: FinForgotPasswordViewModel
    @State private var otpVM: FinOtpRequestViewModel
    @State private var verifyVM: FinOtpVerifyViewModel
    @State private var showOtpFlow = false
    private let factory: AuthViewModelFactory

    @MainActor
    init(viewModel: FinForgotPasswordViewModel, factory: AuthViewModelFactory) {
        self.viewModel = viewModel
        self.factory = factory
        _otpVM = State(initialValue: factory.makeOtpRequest())
        _verifyVM = State(initialValue: factory.makeOtpVerify())
    }

    var body: some View {
        ScrollView {
            VStack(spacing: FinSpacing.lg) {
                VStack(spacing: FinSpacing.sm) {
                    Image(systemName: "questionmark.circle")
                        .font(.system(size: 42))
                        .foregroundStyle(FinColors.textPrimary)

                    Text("Forgot Password?")
                        .font(FinTypography.sectionTitle())

                    Text("Please enter the email address associated with your account.")
                        .font(FinTypography.body())
                        .foregroundStyle(FinColors.textSecondary)
                        .multilineTextAlignment(.center)
                }

                FinTextField(title: "Enter your email address", text: $viewModel.email)

                if let confirmation = viewModel.confirmationMessage {
                    Text(confirmation)
                        .font(FinTypography.caption())
                        .foregroundStyle(FinColors.textPrimary)
                }

                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(FinTypography.caption())
                        .foregroundStyle(FinColors.danger)
                }

                FinPrimaryButton(title: viewModel.isLoading ? "Sending..." : "Continue with OTP") {
                    if viewModel.validateForOtp() {
                        otpVM.pendingContext = .reset(email: viewModel.email)
                        otpVM.email = viewModel.email
                        showOtpFlow = true
                    }
                }
                .disabled(viewModel.isLoading)

                Spacer(minLength: FinSpacing.xl)
            }
            .padding(FinSpacing.lg)
        }
        .background(FinColors.background)
        .navigationTitle("Forgot Password")
        .navigationDestination(isPresented: $showOtpFlow) {
            FinOtpRequestView(viewModel: otpVM, verifyViewModel: verifyVM)
        }
    }
}
