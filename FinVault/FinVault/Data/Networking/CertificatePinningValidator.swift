import Foundation
import Security
import CryptoKit

struct CertificatePinningValidator: Sendable {
    enum Decision: Sendable, Equatable {
        case trust
        case reject(reason: String)
    }

    let pinnedSPKIHashes: Set<Data>

    func evaluate(trust: SecTrust) -> Decision {
        var cfError: CFError?
        guard SecTrustEvaluateWithError(trust, &cfError) else {
            return .reject(reason: "SecTrustEvaluateWithError failed")
        }

        let count = SecTrustGetCertificateCount(trust)
        guard count > 0 else { return .reject(reason: "Empty certificate chain") }

        for index in 0..<count {
            guard let certificate = SecTrustGetCertificateAtIndex(trust, index) else { continue }
            if let hash = Self.spkiSHA256(for: certificate), pinnedSPKIHashes.contains(hash) {
                return .trust
            }
        }
        return .reject(reason: "No pinned SPKI hash matched the chain")
    }

    static func spkiSHA256(for certificate: SecCertificate) -> Data? {
        guard let publicKey = SecCertificateCopyKey(certificate) else { return nil }
        var cfError: Unmanaged<CFError>?
        guard let keyData = SecKeyCopyExternalRepresentation(publicKey, &cfError) as Data? else {
            return nil
        }
        let digest = SHA256.hash(data: keyData)
        return Data(digest)
    }
}
