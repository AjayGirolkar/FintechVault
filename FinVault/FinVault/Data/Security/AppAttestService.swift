import Foundation
import DeviceCheck
import OSLog

enum AttestationResult: Sendable, Equatable {
    case attested
    case degraded(reason: String)
}

protocol AppAttestServicing: Sendable {
    func prepare() async -> AttestationResult
    func assertion(for request: Data) async throws -> Data
}

struct AppAttestService: AppAttestServicing {
    private static let keyIdentifierTag = "attest.keyId.v1"
    private let service = DCAppAttestService.shared
    private let keychain: any KeychainServicing

    init(keychain: any KeychainServicing) {
        self.keychain = keychain
    }

    func prepare() async -> AttestationResult {
        guard service.isSupported else {
            Logger.security.warning("App Attest not supported; booting in degraded-trust mode")
            return .degraded(reason: "DCAppAttestService.isSupported == false")
        }
        do {
            let keyID = try await existingOrNewKeyIdentifier()
            let challenge = makeChallenge()
            _ = try await service.attestKey(keyID, clientDataHash: challenge)
            return .attested
        } catch {
            Logger.security.error("App Attest prepare failed: \(error.localizedDescription, privacy: .public)")
            return .degraded(reason: error.localizedDescription)
        }
    }

    func assertion(for request: Data) async throws -> Data {
        guard service.isSupported else {
            throw VaultError.attestation(.unsupported)
        }
        do {
            let keyID = try await existingOrNewKeyIdentifier()
            return try await service.generateAssertion(keyID, clientDataHash: request)
        } catch {
            throw VaultError.attestation(.assertionFailed)
        }
    }

    private func existingOrNewKeyIdentifier() async throws -> String {
        if let existing = try keychain.get(Self.keyIdentifierTag, prompt: nil),
           let keyID = String(data: existing, encoding: .utf8) {
            return keyID
        }
        let keyID = try await service.generateKey()
        guard let data = keyID.data(using: .utf8) else {
            throw VaultError.attestation(.keyGenerationFailed)
        }
        try keychain.set(data, for: Self.keyIdentifierTag, protection: .whenPasscodeSetThisDeviceOnly)
        return keyID
    }

    private func makeChallenge() -> Data {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes)
    }
}
