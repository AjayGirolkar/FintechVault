import SwiftUI

struct FinLoginView: View {
    @Bindable var viewModel: FinLoginViewModel
    @State private var forgotVM: FinForgotPasswordViewModel
    @State private var otpVM: FinOtpRequestViewModel
    @State private var verifyVM: FinOtpVerifyViewModel
    @State private var showForgot = false
    @State private var showOtpFlow = false
    private let factory: AuthViewModelFactory

    @MainActor
    init(viewModel: FinLoginViewModel, factory: AuthViewModelFactory) {
        self.viewModel = viewModel
        self.factory = factory
        _forgotVM = State(initialValue: factory.makeForgotPassword())
        _otpVM = State(initialValue: factory.makeOtpRequest())
        _verifyVM = State(initialValue: factory.makeOtpVerify())
    }

    var body: some View {
        ScrollView {
            VStack(spacing: FinSpacing.lg) {
                VStack(alignment: .leading, spacing: FinSpacing.sm) {
                    Text("Login")
                        .font(FinTypography.title())
                    Text("Please login to your account")
                        .font(FinTypography.body())
                        .foregroundStyle(FinColors.textSecondary)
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
                    Button("Forgot password?") {
                        showForgot = true
                    }
                    .font(FinTypography.caption())
                }

                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(FinTypography.caption())
                        .foregroundStyle(FinColors.danger)
                }

                FinPrimaryButton(title: viewModel.isLoading ? "Logging in..." : "Continue with OTP") {
                    if viewModel.validateForOtp() {
                        otpVM.pendingContext = .login(
                            email: viewModel.email,
                            password: viewModel.password,
                            rememberMe: viewModel.rememberMe
                        )
                        otpVM.email = viewModel.email
                        showOtpFlow = true
                    }
                }
                .disabled(viewModel.isLoading)

                FinSecondaryButton(title: "Mock Login") {
                    if viewModel.email.isEmpty { viewModel.email = "demo@fintechvault.com" }
                    if viewModel.password.isEmpty { viewModel.password = "password123" }
                    viewModel.rememberMe = true
                    Task { await viewModel.signIn() }
                }
                .disabled(viewModel.isLoading)

                Divider().padding(.vertical, FinSpacing.xs)

                VStack(spacing: FinSpacing.sm) {
                    FinSocialButton(title: "Continue with Google", systemImage: "g.circle") {
                        Task { await viewModel.signInWithGoogle() }
                    }
                    FinSocialButton(title: "Continue with Apple", systemImage: "apple.logo") {
                        Task { await viewModel.signInWithApple() }
                    }
                }
                .disabled(viewModel.isLoading)

                Spacer(minLength: FinSpacing.xl)
            }
            .padding(FinSpacing.lg)
        }
        .background(FinColors.background)
        .navigationTitle("Login")
        .navigationDestination(isPresented: $showForgot) {
            FinForgotPasswordView(viewModel: forgotVM, factory: factory)
        }
        .navigationDestination(isPresented: $showOtpFlow) {
            FinOtpRequestView(viewModel: otpVM, verifyViewModel: verifyVM)
        }
    }
}
