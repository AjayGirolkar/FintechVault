import Foundation
import CryptoKit

protocol CryptoServicing: Sendable {
    func seal(_ plaintext: Data) throws -> Data
    func open(_ combined: Data) throws -> Data
    func rotateKey() throws
}

struct CryptoService: CryptoServicing {
    private static let keyTag = "crypto.masterKey.v1"
    private let keychain: any KeychainServicing

    init(keychain: any KeychainServicing) {
        self.keychain = keychain
    }

    func seal(_ plaintext: Data) throws -> Data {
        let key = try loadOrCreateKey()
        let sealedBox: AES.GCM.SealedBox
        do {
            sealedBox = try AES.GCM.seal(plaintext, using: key)
        } catch {
            throw VaultError.crypto(.keyGenerationFailed)
        }
        guard let combined = sealedBox.combined else {
            throw VaultError.crypto(.invalidCiphertext)
        }
        return combined
    }

    func open(_ combined: Data) throws -> Data {
        let key = try loadOrCreateKey()
        let sealedBox: AES.GCM.SealedBox
        do {
            sealedBox = try AES.GCM.SealedBox(combined: combined)
        } catch {
            throw VaultError.crypto(.invalidCiphertext)
        }
        do {
            return try AES.GCM.open(sealedBox, using: key)
        } catch CryptoKitError.authenticationFailure {
            throw VaultError.crypto(.authenticationFailed)
        } catch {
            throw VaultError.crypto(.authenticationFailed)
        }
    }

    func rotateKey() throws {
        try keychain.remove(Self.keyTag)
        _ = try loadOrCreateKey()
    }

    private func loadOrCreateKey() throws -> SymmetricKey {
        if let data = try keychain.get(Self.keyTag, prompt: nil) {
            return SymmetricKey(data: data)
        }
        let key = SymmetricKey(size: .bits256)
        let rawData = key.withUnsafeBytes { Data($0) }
        try keychain.set(rawData, for: Self.keyTag, protection: .whenPasscodeSetThisDeviceOnly)
        return key
    }
}
