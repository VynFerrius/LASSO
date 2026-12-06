import Foundation
import Security

/// Where API keys live. The app uses the Keychain; demo mode and tests use
/// memory so nothing is written to the system.
public protocol APIKeyStore: AnyObject {
    func key(for provider: Provider) throws -> String?
    func setKey(_ key: String?, for provider: Provider) throws
}

public enum KeychainError: LocalizedError, Equatable {
    case unexpectedStatus(OSStatus)

    public var errorDescription: String? {
        switch self {
        case .unexpectedStatus(let status):
            let message = SecCopyErrorMessageString(status, nil) as String? ?? "OSStatus \(status)"
            return "Keychain: \(message)"
        }
    }
}

/// Generic-password items in the login Keychain, one per provider.
public final class KeychainKeyStore: APIKeyStore {
    private let service: String

    public init(service: String = "io.github.lasso.LASSO.api-keys") {
        self.service = service
    }

    private func baseQuery(_ provider: Provider) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: provider.rawValue,
        ]
    }

    public func key(for provider: Provider) throws -> String? {
        var query = baseQuery(provider)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        switch status {
        case errSecSuccess:
            guard let data = item as? Data else { return nil }
            return String(data: data, encoding: .utf8)
        case errSecItemNotFound:
            return nil
        default:
            throw KeychainError.unexpectedStatus(status)
        }
    }

    public func setKey(_ key: String?, for provider: Provider) throws {
        let trimmed = key?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let query = baseQuery(provider)
        if trimmed.isEmpty {
            let status = SecItemDelete(query as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else {
                throw KeychainError.unexpectedStatus(status)
            }
            return
        }
        let data = Data(trimmed.utf8)
        let update: [String: Any] = [kSecValueData as String: data]
        let status = SecItemUpdate(query as CFDictionary, update as CFDictionary)
        if status == errSecItemNotFound {
            var add = query
            add[kSecValueData as String] = data
            add[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlocked
            add[kSecAttrLabel as String] = "LASSO – \(provider.displayName) API key"
            let addStatus = SecItemAdd(add as CFDictionary, nil)
            guard addStatus == errSecSuccess else { throw KeychainError.unexpectedStatus(addStatus) }
        } else if status != errSecSuccess {
            throw KeychainError.unexpectedStatus(status)
        }
    }
}

/// Keys kept only for the lifetime of the process.
public final class InMemoryKeyStore: APIKeyStore {
    private var keys: [Provider: String]
    private let lock = NSLock()

    public init(_ keys: [Provider: String] = [:]) {
        self.keys = keys
    }

    public func key(for provider: Provider) throws -> String? {
        lock.withLock { keys[provider] }
    }

    public func setKey(_ key: String?, for provider: Provider) throws {
        let trimmed = key?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        lock.withLock { keys[provider] = trimmed.isEmpty ? nil : trimmed }
    }
}
