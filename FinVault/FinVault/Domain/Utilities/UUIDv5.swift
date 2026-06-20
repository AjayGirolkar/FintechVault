import Foundation
import CryptoKit

/// RFC 4122 version-5 (name-based, SHA-1) UUIDs.
///
/// Deterministic: the same `(namespace, name)` pair always yields the same UUID.
/// Imported transactions have no server-assigned id, so we derive a stable id from
/// their content — that makes re-imports of the same statement collapse onto the
/// existing rows instead of creating duplicates. See `ParsedTransaction.dedupID`.
enum UUIDv5 {
    /// Generates a version-5 UUID from a namespace UUID and a UTF-8 name.
    static func generate(namespace: UUID, name: String) -> UUID {
        // Namespace bytes, in canonical (big-endian) order — `uuid_t` already stores
        // the 16 bytes in the order they appear in the string form.
        var input = withUnsafeBytes(of: namespace.uuid) { Array($0) }
        input.append(contentsOf: Array(name.utf8))

        var digest = Array(Insecure.SHA1.hash(data: Data(input))) // 20 bytes; we use first 16
        digest[6] = (digest[6] & 0x0F) | 0x50 // version 5
        digest[8] = (digest[8] & 0x3F) | 0x80 // RFC 4122 variant

        let b = digest
        let bytes: uuid_t = (
            b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7],
            b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15]
        )
        return UUID(uuid: bytes)
    }
}

extension UUID {
    /// Stable namespace for FinVault's deterministic import ids.
    ///
    /// **Do not change.** Changing this value would alter every derived dedup id and
    /// break duplicate detection for statements already imported on users' devices.
    static let finVaultImportNamespace = UUID(uuidString: "D9A7B6C5-4E3F-4A2B-8C1D-0E9F8A7B6C5D")!
}
