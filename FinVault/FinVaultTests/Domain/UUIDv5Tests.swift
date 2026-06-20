import Foundation
import Testing
@testable import FinVault

@Suite("UUIDv5")
struct UUIDv5Tests {

    // RFC 4122 DNS namespace.
    private static let dnsNamespace = UUID(uuidString: "6BA7B810-9DAD-11D1-80B4-00C04FD430C8")!

    @Test func matches_known_rfc_vector() {
        // Well-known v5 vector: DNS namespace + "www.example.com".
        let id = UUIDv5.generate(namespace: Self.dnsNamespace, name: "www.example.com")
        #expect(id.uuidString.lowercased() == "2ed6657d-e927-568b-95e1-2665a8aea6a2")
    }

    @Test func is_deterministic() {
        let a = UUIDv5.generate(namespace: .finVaultImportNamespace, name: "acct|2024-01-01|250|swiggy|debit")
        let b = UUIDv5.generate(namespace: .finVaultImportNamespace, name: "acct|2024-01-01|250|swiggy|debit")
        #expect(a == b)
    }

    @Test func different_name_yields_different_id() {
        let a = UUIDv5.generate(namespace: .finVaultImportNamespace, name: "one")
        let b = UUIDv5.generate(namespace: .finVaultImportNamespace, name: "two")
        #expect(a != b)
    }

    @Test func sets_version_and_variant_bits() {
        let id = UUIDv5.generate(namespace: .finVaultImportNamespace, name: "bits")
        let bytes = withUnsafeBytes(of: id.uuid) { Array($0) }
        #expect((bytes[6] & 0xF0) == 0x50)       // version 5
        #expect((bytes[8] & 0xC0) == 0x80)       // RFC 4122 variant
    }
}
