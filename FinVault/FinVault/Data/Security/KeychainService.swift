import Foundation
import Security

protocol KeychainServicing: Sendable {
    func set(_ data: Data, for key: String, protection: KeychainProtection) throws
    func get(_ key: String, prompt: String?) throws -> Data?
    func remove(_ key: String) throws
}

enum KeychainProtection: Sendable {
    case whenPasscodeSetThisDeviceOnly
    case biometricCurrentSet

    var accessibility: CFString {
        switch self {
        case .whenPasscodeSetThisDeviceOnly: return kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly
        case .biometricCurrentSet:            return kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly
        }
    }

    func accessControl() throws -> SecAccessControl? {
        switch self {
        case .whenPasscodeSetThisDeviceOnly:
            return nil
        case .biometricCurrentSet:
            var cfError: Unmanaged<CFError>?
            let control = SecAccessControlCreateWithFlags(
                nil,
                accessibility,
                [.biometryCurrentSet, .or, .devicePasscode],
                &cfError
            )
            if let control { return control }
            throw VaultError.keychain(.unhandled(status: -1))
        }
    }
}

struct KeychainService: KeychainServicing, @unchecked Sendable {
    private static let service = "com.ajaygirolkar.fintechvault.keychain"
    private let accessGroup: String?

    init(accessGroup: String? = nil) {
        self.accessGroup = accessGroup
    }

    func set(_ data: Data, for key: String, protection: KeychainProtection) throws {
        var attributes: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: key,
            kSecValueData as String: data
        ]

        if let accessGroup {
            attributes[kSecAttrAccessGroup as String] = accessGroup
        }

        if let control = try protection.accessControl() {
            attributes[kSecAttrAccessControl as String] = control
        } else {
            attributes[kSecAttrAccessible as String] = protection.accessibility
        }

        SecItemDelete(attributes as CFDictionary)
        let status = SecItemAdd(attributes as CFDictionary, nil)
        try Self.throwIfError(status)
    }

    func get(_ key: String, prompt: String? = nil) throws -> Data? {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        if let accessGroup {
            query[kSecAttrAccessGroup as String] = accessGroup
        }
        if let prompt {
            query[kSecUseOperationPrompt as String] = prompt
        }

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        try Self.throwIfError(status)
        return result as? Data
    }

    func remove(_ key: String) throws {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: key
        ]
        if let accessGroup {
            query[kSecAttrAccessGroup as String] = accessGroup
        }
        let status = SecItemDelete(query as CFDictionary)
        if status == errSecItemNotFound { return }
        try Self.throwIfError(status)
    }

    private static func throwIfError(_ status: OSStatus) throws {
        guard status != errSecSuccess else { return }
        switch status {
        case errSecItemNotFound:           throw VaultError.keychain(.itemNotFound)
        case errSecDuplicateItem:          throw VaultError.keychain(.duplicate)
        case errSecAuthFailed:             throw VaultError.keychain(.authFailed)
        case errSecInteractionNotAllowed:  throw VaultError.keychain(.interactionNotAllowed)
        default:                           throw VaultError.keychain(.unhandled(status: status))
        }
    }
}
