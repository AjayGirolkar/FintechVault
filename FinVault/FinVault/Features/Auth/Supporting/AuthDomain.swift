import Foundation

struct AuthUser: Sendable, Equatable, Codable {
    let id: UUID
    let name: String
    let email: String
}

struct AuthTokens: Sendable {
    let accessToken: String
    let refreshToken: String
}

protocol SignInUseCasing: Sendable {
    func execute(email: String, password: String) async throws -> (AuthUser, AuthTokens)
}

protocol SignUpUseCasing: Sendable {
    func execute(name: String, email: String, password: String) async throws -> (AuthUser, AuthTokens)
}

protocol ResetPasswordUseCasing: Sendable {
    func execute(email: String) async throws
}

protocol SocialAuthServicing: Sendable {
    func signInWithGoogle() async throws -> AuthUser
    func signInWithApple() async throws -> AuthUser
}

protocol PhoneAuthServicing: Sendable {
    func sendCode(to phoneNumber: String) async throws -> String
    func verify(verificationID: String, code: String) async throws -> AuthUser
}

protocol EmailLinkAuthServicing: Sendable {
    func sendLink(to email: String) async throws
    func isSignInLink(_ url: String) -> Bool
}

protocol TokenProviding: Sendable {
    func store(accessToken: String, refreshToken: String) async throws
    func clearTokens() async throws
}

protocol AuthUserStoreing: Sendable {
    func save(user: AuthUser) async throws
    func loadCurrentUser() async throws -> AuthUser?
    func clearCurrentUser() async throws
}
