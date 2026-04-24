import SwiftUI

struct FinAuthLandingView: View {
    var viewModel: FinAuthLandingViewModel
    let onLogin: () -> Void
    let onSignup: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: FinSpacing.lg) {
                VStack(spacing: FinSpacing.sm) {
                    Image(systemName: "bolt.shield.fill")
                        .font(.system(size: 42))
                        .foregroundStyle(FinColors.textPrimary)

                    Text("FinVault")
                        .font(FinTypography.title())

                    Text("Secure, minimal and fast personal finance.")
                        .font(FinTypography.body())
                        .foregroundStyle(FinColors.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, FinSpacing.xl)

                FinPrimaryButton(title: "Login", action: onLogin)
                FinSecondaryButton(title: "Sign up", action: onSignup)

                Divider().padding(.vertical, FinSpacing.sm)

                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(FinTypography.caption())
                        .foregroundStyle(FinColors.danger)
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: FinSpacing.sm) {
                    FinSocialButton(title: "Continue with Google", systemImage: "g.circle") {
                        Task { await viewModel.signInWithGoogle() }
                    }
                    .disabled(viewModel.isLoading)

                    FinSocialButton(title: "Continue with Apple", systemImage: "apple.logo") {
                        Task { await viewModel.signInWithApple() }
                    }
                    .disabled(viewModel.isLoading)
                }

                Spacer(minLength: FinSpacing.xl)
            }
            .padding(FinSpacing.lg)
        }
        .background(FinColors.background)
    }
}
