import Foundation
import OSLog

final class PinnedURLSessionDelegate: NSObject, URLSessionDelegate {
    private let validator: CertificatePinningValidator

    init(validator: CertificatePinningValidator) {
        self.validator = validator
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let serverTrust = challenge.protectionSpace.serverTrust else {
            completionHandler(.performDefaultHandling, nil)
            return
        }

        switch validator.evaluate(trust: serverTrust) {
        case .trust:
            completionHandler(.useCredential, URLCredential(trust: serverTrust))
        case .reject(let reason):
            Logger.network.error("Pin validation failed: \(reason, privacy: .public)")
            completionHandler(.cancelAuthenticationChallenge, nil)
        }
    }
}
