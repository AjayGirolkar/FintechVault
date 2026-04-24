import SwiftUI

struct FinSignupView: View {
    @Bindable var viewModel: FinSignupViewModel
    @State private var otpVM: FinOtpRequestViewModel
    @State private var verifyVM: FinOtpVerifyViewModel
    @State private var agreeTerms = false
    @State private var showOtpFlow = false
    private let factory: AuthViewModelFactory

    @MainActor
    init(viewModel: FinSignupViewModel, factory: AuthViewModelFactory) {
        self.viewModel = viewModel
        self.factory = factory
        _otpVM = State(initialValue: factory.makeOtpRequest())
        _verifyVM = State(initialValue: factory.makeOtpVerify())
    }

    var body: some View {
        ScrollView {
            VStack(spacing: FinSpacing.lg) {
                VStack(alignment: .leading, spacing: FinSpacing.sm) {
                    Text("Sign up")
                        .font(FinTypography.title())
                    Text("Let's keep it quick, just 2 steps and you're in")
                        .font(FinTypography.body())
                        .foregroundStyle(FinColors.textSecondary)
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

                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(FinTypography.caption())
                        .foregroundStyle(FinColors.danger)
                }

                FinPrimaryButton(title: viewModel.isLoading ? "Creating account..." : "Verify with OTP") {
                    guard agreeTerms else { return }
                    if viewModel.prepareForOtp() {
                        otpVM.pendingContext = .signup(
                            name: viewModel.name,
                            email: viewModel.email,
                            password: viewModel.password
                        )
                        otpVM.email = viewModel.email
                        showOtpFlow = true
                    }
                }
                .disabled(viewModel.isLoading || !agreeTerms)

                Divider().padding(.vertical, FinSpacing.xs)

                VStack(spacing: FinSpacing.sm) {
                    FinSocialButton(title: "Continue with Google", systemImage: "g.circle") {}
                    FinSocialButton(title: "Continue with Apple", systemImage: "apple.logo") {}
                }

                Spacer(minLength: FinSpacing.xl)
            }
            .padding(FinSpacing.lg)
        }
        .background(FinColors.background)
        .navigationTitle("Register")
        .navigationDestination(isPresented: $showOtpFlow) {
            FinOtpRequestView(viewModel: otpVM, verifyViewModel: verifyVM)
        }
    }
}
