import Foundation
import Testing
@testable import FinVault

@Suite("KeychainService", .serialized)
struct KeychainServiceTests {
    private let keychain = KeychainService(service: "com.ajaygirolkar.fintechvault.keychain.tests")

    @Test func set_then_get_roundTrips_data() throws {
        let key = uniqueKey()
        let value = Data("secret".utf8)
        defer { try? keychain.remove(key) }

        try keychain.set(value, for: key, protection: .whenPasscodeSetThisDeviceOnly)
        let fetched = try keychain.get(key, prompt: nil)

        #expect(fetched == value)
    }

    @Test func set_overwrites_existing_value() throws {
        let key = uniqueKey()
        defer { try? keychain.remove(key) }

        try keychain.set(Data("first".utf8), for: key, protection: .whenPasscodeSetThisDeviceOnly)
        try keychain.set(Data("second".utf8), for: key, protection: .whenPasscodeSetThisDeviceOnly)

        let fetched = try keychain.get(key, prompt: nil)
        #expect(fetched == Data("second".utf8))
    }

    @Test func get_returns_nil_for_missing_key() throws {
        let fetched = try keychain.get(uniqueKey(), prompt: nil)
        #expect(fetched == nil)
    }

    @Test func remove_of_missing_key_does_not_throw() throws {
        try keychain.remove(uniqueKey())
    }

    @Test func set_then_remove_then_get_returns_nil() throws {
        let key = uniqueKey()
        try keychain.set(Data("ephemeral".utf8), for: key, protection: .whenPasscodeSetThisDeviceOnly)
        try keychain.remove(key)
        #expect(try keychain.get(key, prompt: nil) == nil)
    }

    private func uniqueKey() -> String { "test-\(UUID().uuidString)" }
}
