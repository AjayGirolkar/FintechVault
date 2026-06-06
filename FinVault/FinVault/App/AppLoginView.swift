import SwiftUI
import ThemeKit

/// App-owned auth flow. Replaces iOSKit's `AuthRootView`/`LoginView` for the `.auth` route, but is
/// styled to match the original FinVault look 1:1 by reusing the same public `@Environment(\.theme)`
/// (ThemeKit `DefaultTheme`) and the same layout/spacing as iOSKit's auth components.
///
/// Why an app copy at all: iOSKit's `LoginView` is non-`public` and its primary button routes to the
/// **phone OTP** flow — it never calls `LoginViewModel.signIn()`, and phone OTP needs Supabase phone
/// provider + Test-OTP config we don't have, so password login was unreachable. iOSKit is a *remote*
/// pinned SPM package, so the view can't be patched from here. This recreates the old UI (a first-time
/// **Landing** → themed **Login**) with the **Login** button wired to the live email/password path.
/// OTP/Google/Apple remain available; "Continue with OTP" presents the unchanged iOSKit flow in a sheet.
struct AppLoginView: View {
    @State private var viewModel: LoginViewModel
    @State private var showLogin = false
    private let factory: AuthViewModelFactory
    private let config: AuthKitConfig

    @MainActor
    init(factory: AuthViewModelFactory, config: AuthKitConfig) {
        self.factory = factory
        self.config = config
        _viewModel = State(initialValue: factory.makeLogin())
    }

    var body: some View {
        NavigationStack {
            LandingScreen(
                viewModel: viewModel,
                config: config,
                onLogin: { showLogin = true }
            )
            .navigationDestination(isPresented: $showLogin) {
                LoginScreen(viewModel: viewModel, factory: factory, config: config)
            }
        }
    }
}

// MARK: - Landing (first-time)

private struct LandingScreen: View {
    @Bindable var viewModel: LoginViewModel
    let config: AuthKitConfig
    let onLogin: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        ScrollView {
            VStack(spacing: AuthLayout.lg) {
                VStack(spacing: AuthLayout.sm) {
                    Image(systemName: "bolt.shield.fill")
                        .font(.system(size: 42))
                        .foregroundStyle(theme.primary)
                    Text(config.appName)
                        .font(theme.titleFont)
                        .foregroundStyle(theme.textPrimary)
                    if !config.appTagline.isEmpty {
                        Text(config.appTagline)
                            .font(theme.bodyFont)
                            .foregroundStyle(theme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.top, AuthLayout.xl)

                ThemedPrimaryButton(title: "Get Started", action: onLogin)

                Divider().padding(.vertical, AuthLayout.sm)

                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(theme.captionFont)
                        .foregroundStyle(theme.error)
                        .multilineTextAlignment(.center)
                }

                socialButtons(viewModel: viewModel, config: config)

                Spacer(minLength: AuthLayout.xl)
            }
            .padding(AuthLayout.lg)
        }
        .background(theme.background)
        .navigationTitle("")
    }
}

// MARK: - Login (returning)

private struct LoginScreen: View {
    @Bindable var viewModel: LoginViewModel
    let factory: AuthViewModelFactory
    let config: AuthKitConfig
    @State private var showOtpFlow = false
    @Environment(\.theme) private var theme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AuthLayout.lg) {
                VStack(alignment: .leading, spacing: AuthLayout.sm) {
                    Text(config.strings.loginTitle)
                        .font(theme.titleFont)
                        .foregroundStyle(theme.textPrimary)
                    Text(config.strings.loginSubtitle)
                        .font(theme.bodyFont)
                        .foregroundStyle(theme.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                ThemedField(title: "E-mail Address", text: $viewModel.email, isSecure: false)
                ThemedField(title: "Password", text: $viewModel.password, isSecure: true)

                HStack {
                    Toggle(config.strings.rememberMeLabel, isOn: $viewModel.rememberMe)
                        .toggleStyle(SwitchToggleStyle(tint: theme.primary))
                    Spacer()
                    Button(config.strings.forgotPasswordLabel) {}
                        .font(theme.captionFont)
                        .foregroundStyle(theme.primary)
                }

                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(theme.captionFont)
                        .foregroundStyle(theme.error)
                }

                // Primary = email/password login (the working path).
                ThemedPrimaryButton(
                    title: viewModel.isLoading ? "Signing in…" : config.strings.loginButtonLabel
                ) {
                    Task { await viewModel.signIn() }
                }
                .disabled(viewModel.isLoading)
                .accessibilityIdentifier("auth.login")

                // Secondary = original iOSKit OTP flow (phone provider config pending).
                Button(config.strings.continueWithOtpLabel) { showOtpFlow = true }
                    .font(theme.bodyFont)
                    .foregroundStyle(theme.primary)
                    .frame(maxWidth: .infinity)
                    .disabled(viewModel.isLoading)
                    .accessibilityIdentifier("auth.otp")

                #if DEBUG
                // Debug-only: prefill the Ajay test persona and hit the LIVE Supabase
                // email/password path. Creds from supabase/seed.sql (Password123!).
                Button("Login with Mock (Ajay)") {
                    viewModel.email = "ajay.test@finvault.app"
                    viewModel.password = "Password123!"
                    Task { await viewModel.signIn() }
                }
                .font(theme.captionFont)
                .foregroundStyle(theme.textSecondary)
                .frame(maxWidth: .infinity)
                .disabled(viewModel.isLoading)
                .accessibilityIdentifier("auth.mockLogin")
                #endif

                Divider().padding(.vertical, AuthLayout.xs)

                socialButtons(viewModel: viewModel, config: config)

                Spacer(minLength: AuthLayout.xl)
            }
            .padding(AuthLayout.lg)
        }
        .background(theme.background)
        .navigationTitle(config.strings.loginTitle)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showOtpFlow) {
            AuthRootView(factory: factory, config: config)
        }
    }
}

// MARK: - Shared themed pieces (mirror iOSKit's non-public AuthComponents)

private enum AuthLayout {
    static let xs: CGFloat = 6
    static let sm: CGFloat = 10
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
}

@MainActor
@ViewBuilder
private func socialButtons(viewModel: LoginViewModel, config: AuthKitConfig) -> some View {
    VStack(spacing: AuthLayout.sm) {
        ThemedSocialButton(title: config.strings.googleButtonLabel, systemImage: "g.circle") {
            Task { await viewModel.signInWithGoogle() }
        }
        ThemedSocialButton(title: config.strings.appleButtonLabel, systemImage: "apple.logo") {
            Task { await viewModel.signInWithApple() }
        }
    }
    .disabled(viewModel.isLoading)
}

private struct ThemedPrimaryButton: View {
    let title: String
    let action: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(theme.bodyFont)
                .foregroundColor(theme.onPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, AuthLayout.md)
                .background(theme.primary)
                .clipShape(RoundedRectangle(cornerRadius: theme.cornerRadiusMedium, style: .continuous))
        }
    }
}

private struct ThemedSocialButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: action) {
            HStack(spacing: AuthLayout.sm) {
                Image(systemName: systemImage)
                Text(title).font(theme.bodyFont)
            }
            .foregroundColor(theme.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, AuthLayout.md)
            .background(theme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: theme.cornerRadiusMedium, style: .continuous)
                    .stroke(theme.border, lineWidth: 1)
            )
        }
    }
}

private struct ThemedField: View {
    let title: String
    @Binding var text: String
    let isSecure: Bool
    @Environment(\.theme) private var theme

    var body: some View {
        Group {
            if isSecure {
                SecureField(title, text: $text)
                    .textContentType(.password)
            } else {
                TextField(title, text: $text)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
        }
        .font(theme.bodyFont)
        .padding(AuthLayout.md)
        .background(theme.surfaceSecondary)
        .clipShape(RoundedRectangle(cornerRadius: theme.cornerRadiusMedium, style: .continuous))
    }
}
