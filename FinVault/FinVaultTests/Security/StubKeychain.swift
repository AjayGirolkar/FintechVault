import Foundation
@testable import FinVault

final class StubKeychain: KeychainServicing, @unchecked Sendable {
    private let lock = NSLock()
    private var store: [String: (Data, KeychainProtection)] = [:]
    var throwOnSet: (any Error)?
    var throwOnGet: (any Error)?

    func set(_ data: Data, for key: String, protection: KeychainProtection) throws {
        if let error = throwOnSet { throw error }
        lock.lock(); defer { lock.unlock() }
        store[key] = (data, protection)
    }

    func get(_ key: String, prompt: String?) throws -> Data? {
        if let error = throwOnGet { throw error }
        lock.lock(); defer { lock.unlock() }
        return store[key]?.0
    }

    func remove(_ key: String) throws {
        lock.lock(); defer { lock.unlock() }
        store.removeValue(forKey: key)
    }

    func protection(for key: String) -> KeychainProtection? {
        lock.lock(); defer { lock.unlock() }
        return store[key]?.1
    }

    func reset() {
        lock.lock(); defer { lock.unlock() }
        store.removeAll()
        throwOnSet = nil
        throwOnGet = nil
    }
}
