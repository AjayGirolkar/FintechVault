import Foundation
import Testing
@testable import FinVault

@Suite("CryptoService")
struct CryptoServiceTests {
    @Test func seal_then_open_roundTrips_plaintext() throws {
        let service = CryptoService(keychain: StubKeychain())
        let plaintext = Data("hello vault".utf8)

        let sealed = try service.seal(plaintext)
        let opened = try service.open(sealed)

        #expect(opened == plaintext)
    }

    @Test func open_rejects_tampered_ciphertext() throws {
        let service = CryptoService(keychain: StubKeychain())
        let plaintext = Data("sensitive".utf8)
        var sealed = try service.seal(plaintext)

        sealed[sealed.count - 1] ^= 0xFF

        #expect(throws: SecurityKitError.self) {
            _ = try service.open(sealed)
        }
    }

    @Test func nonce_is_unique_across_seals_of_identical_plaintext() throws {
        let service = CryptoService(keychain: StubKeychain())
        let plaintext = Data("identical".utf8)

        let a = try service.seal(plaintext)
        let b = try service.seal(plaintext)

        #expect(a != b)
    }

    @Test func rotateKey_invalidates_previous_ciphertext() throws {
        let keychain = StubKeychain()
        let service = CryptoService(keychain: keychain)
        let plaintext = Data("will outlive key".utf8)
        let sealed = try service.seal(plaintext)

        try service.rotateKey()

        #expect(throws: SecurityKitError.self) {
            _ = try service.open(sealed)
        }
    }

    @Test func open_rejects_malformed_ciphertext() throws {
        let service = CryptoService(keychain: StubKeychain())
        let bogus = Data([0x00, 0x01, 0x02])

        #expect(throws: SecurityKitError.self) {
            _ = try service.open(bogus)
        }
    }
}
