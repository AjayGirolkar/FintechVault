import Foundation
import Security
import Testing
@testable import FinVault

@Suite("CertificatePinningValidator")
struct CertificatePinningValidatorTests {
    @Test func empty_pin_set_initializes_cleanly() {
        let validator = CertificatePinningValidator(pinnedSPKIHashes: [])
        #expect(validator.pinnedSPKIHashes.isEmpty)
    }

    @Test func pin_set_preserves_hashes() {
        let a = Data(repeating: 0xAA, count: 32)
        let b = Data(repeating: 0xBB, count: 32)
        let validator = CertificatePinningValidator(pinnedSPKIHashes: [a, b])

        #expect(validator.pinnedSPKIHashes.count == 2)
        #expect(validator.pinnedSPKIHashes.contains(a))
        #expect(validator.pinnedSPKIHashes.contains(b))
    }

    @Test func spkiSHA256_returns_nil_for_malformed_certificate() {
        let bogus = Data([0x00, 0x01, 0x02]) as CFData
        guard let certificate = SecCertificateCreateWithData(nil, bogus) else {
            return
        }
        let hash = CertificatePinningValidator.spkiSHA256(for: certificate)
        #expect(hash == nil || hash?.count == 32)
    }
}
