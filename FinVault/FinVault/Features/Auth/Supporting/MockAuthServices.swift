import Foundation

struct MockSignInUseCase: SignInUseCasing {
    func execute(email: String, password: String) async throws -> (AuthUser, AuthTokens) {
        try await Task.sleep(nanoseconds: 400_000_000)
        let user = AuthUser(id: UUID(), name: "Ajay Girolkar", email: email)
        return (user, AuthTokens(accessToken: "mock-access", refreshToken: "mock-refresh"))
    }
}

struct MockSignUpUseCase: SignUpUseCasing {
    func execute(name: String, email: String, password: String) async throws -> (AuthUser, AuthTokens) {
        try await Task.sleep(nanoseconds: 400_000_000)
        let user = AuthUser(id: UUID(), name: name, email: email)
        return (user, AuthTokens(accessToken: "mock-access", refreshToken: "mock-refresh"))
    }
}

struct MockResetPasswordUseCase: ResetPasswordUseCasing {
    func execute(email: String) async throws {
        try await Task.sleep(nanoseconds: 300_000_000)
    }
}

struct MockSocialAuthService: SocialAuthServicing {
    func signInWithGoogle() async throws -> AuthUser {
        try await Task.sleep(nanoseconds: 400_000_000)
        return AuthUser(id: UUID(), name: "Ajay Girolkar", email: "ajaygirolkar@gmail.com")
    }

    func signInWithApple() async throws -> AuthUser {
        try await Task.sleep(nanoseconds: 400_000_000)
        return AuthUser(id: UUID(), name: "Ajay Girolkar", email: "ajaygirolkar@gmail.com")
    }
}

struct MockPhoneAuthService: PhoneAuthServicing {
    func sendCode(to phoneNumber: String) async throws -> String {
        try await Task.sleep(nanoseconds: 300_000_000)
        return "mock-verification-id"
    }

    func verify(verificationID: String, code: String) async throws -> AuthUser {
        try await Task.sleep(nanoseconds: 300_000_000)
        return AuthUser(id: UUID(), name: "Ajay Girolkar", email: "user@fintechvault.com")
    }
}

struct MockEmailLinkAuthService: EmailLinkAuthServicing {
    func sendLink(to email: String) async throws {
        try await Task.sleep(nanoseconds: 300_000_000)
    }

    func isSignInLink(_ url: String) -> Bool { false }
}

struct MockTokenProvider: TokenProviding {
    func store(accessToken: String, refreshToken: String) async throws {}
    func clearTokens() async throws {}
}

struct MockAuthUserStore: AuthUserStoreing {
    private static let key = "fintechvault.authUser"

    func save(user: AuthUser) async throws {
        let data = try JSONEncoder().encode(user)
        UserDefaults.standard.set(data, forKey: Self.key)
    }

    func loadCurrentUser() async throws -> AuthUser? {
        guard let data = UserDefaults.standard.data(forKey: Self.key) else { return nil }
        return try JSONDecoder().decode(AuthUser.self, from: data)
    }

    func clearCurrentUser() async throws {
        UserDefaults.standard.removeObject(forKey: Self.key)
    }
}
