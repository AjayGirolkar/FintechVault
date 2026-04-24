import Foundation
import OSLog

@Observable
final class AuthSessionStore {
    struct PendingSignup {
        let name: String
        let email: String
        let password: String
    }

    enum PendingOtpContext {
        case login(email: String, password: String, rememberMe: Bool)
        case signup(name: String, email: String, password: String)
        case reset(email: String)
    }

    private(set) var currentUser: AuthUser?
    var pendingEmailLink: String?
    var pendingSignup: PendingSignup?
    var pendingOtpContext: PendingOtpContext?

    func update(user: AuthUser?) {
        currentUser = user
        Logger.app.info("AuthSessionStore updated user: \(user?.email ?? "nil", privacy: .private)")
    }

    func clearPendingOtpContext() {
        pendingOtpContext = nil
    }
}
