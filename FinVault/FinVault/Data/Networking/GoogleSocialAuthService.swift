import Foundation
import AuthKit
import GoogleSignIn
#if canImport(UIKit)
import UIKit
#endif

/// App-local Google Sign-In: native `GIDSignIn` → Supabase GoTrue `id_token` grant.
///
/// Why app-local instead of iOSKit's `SupabaseSocialAuthService`: iOSKit's social path drives the
/// supabase-swift `SupabaseClient` session, which is **not** the ``SupabaseAuthSession`` that
/// `SupabaseREST` reads its JWT from — so a Google login there would authenticate but never reach
/// PostgREST (the same gap S5 fixed for email/password). This funnels Google's ID token straight into
/// ``SupabaseAuthSession``, so the data path is live the moment sign-in succeeds. Supabase auto-creates
/// the `auth.users` row on first sign-in. Apple is delegated to the injected iOSKit fallback unchanged.
///
/// Setup it depends on: `Skip nonce checks` ON in the Supabase Google provider (iOS GoogleSignIn sends
/// no nonce), the iOS `CLIENT_ID` listed under the provider's "Client IDs", and the `REVERSED_CLIENT_ID`
/// registered as a `CFBundleURLTypes` scheme in Info.plist.
final class GoogleSocialAuthService: SocialAuthServicing {
    private let session: SupabaseAuthSession
    private let appleFallback: any SocialAuthServicing
    private let clientID: String

    init(session: SupabaseAuthSession, appleFallback: any SocialAuthServicing, clientID: String) {
        self.session = session
        self.appleFallback = appleFallback
        self.clientID = clientID
    }

    func signInWithGoogle() async throws -> AuthUser {
        let idToken = try await presentGoogleSignIn()
        let (user, _) = try await session.signInWithIDToken(provider: "google", idToken: idToken)
        return user
    }

    /// Apple is unchanged — delegate to the iOSKit stack (works once Apple provider is enabled).
    func signInWithApple() async throws -> AuthUser {
        try await appleFallback.signInWithApple()
    }

    // MARK: - GoogleSignIn presentation

    @MainActor
    private func presentGoogleSignIn() async throws -> String {
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        guard let presenter = Self.topViewController() else {
            throw GoogleSignInError.noPresenter
        }
        let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: presenter)
        guard let idToken = result.user.idToken?.tokenString else {
            throw GoogleSignInError.missingIDToken
        }
        return idToken
    }

    @MainActor
    private static func topViewController() -> UIViewController? {
        let root = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }?
            .rootViewController
        var top = root
        while let presented = top?.presentedViewController { top = presented }
        return top
    }

    enum GoogleSignInError: LocalizedError {
        case noPresenter
        case missingIDToken

        var errorDescription: String? {
            switch self {
            case .noPresenter: return "No active window to present Google Sign-In."
            case .missingIDToken: return "Google did not return an ID token."
            }
        }
    }
}
