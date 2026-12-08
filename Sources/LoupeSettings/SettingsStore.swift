import Combine
import Foundation
import LoupeHotkey

/// Minimal key/value persistence so the store can run on UserDefaults in
/// the app and purely in memory in demo mode and tests.
public protocol KeyValueStore: AnyObject {
    func data(forKey key: String) -> Data?
    func setData(_ data: Data?, forKey key: String)
}

public final class UserDefaultsStore: KeyValueStore {
    private let defaults: UserDefaults
    public init(_ defaults: UserDefaults = .standard) { self.defaults = defaults }
    public func data(forKey key: String) -> Data? { defaults.data(forKey: key) }
    public func setData(_ data: Data?, forKey key: String) { defaults.set(data, forKey: key) }
}

public final class InMemoryStore: KeyValueStore {
    private var values: [String: Data] = [:]
    public init() {}
    public func data(forKey key: String) -> Data? { values[key] }
    public func setData(_ data: Data?, forKey key: String) { values[key] = data }
}

/// User preferences plus access to API keys.
@MainActor
public final class SettingsStore: ObservableObject {
    enum Keys {
        static let hotkey = "hotkey"
        static let defaultModelID = "defaultModelID"
        static let responseLanguage = "responseLanguage"
        static let onboardingDone = "screenPermissionExplained"
        static let saveHistory = "saveHistory"
    }

    @Published public var hotkey: KeyCombo { didSet { save(hotkey, Keys.hotkey) } }
    @Published public var defaultModelID: String { didSet { save(defaultModelID, Keys.defaultModelID) } }
    @Published public var responseLanguage: ResponseLanguage { didSet { save(responseLanguage, Keys.responseLanguage) } }
    @Published public var hasExplainedScreenPermission: Bool { didSet { save(hasExplainedScreenPermission, Keys.onboardingDone) } }
    /// Keep past captures and conversations in the local history.
    @Published public var saveHistory: Bool { didSet { save(saveHistory, Keys.saveHistory) } }
    /// Providers that currently have a key stored.
    @Published public private(set) var configuredProviders: Set<Provider> = []

    public let environment: AppEnvironment
    private let store: KeyValueStore
    private let keys: APIKeyStore

    public init(environment: AppEnvironment, store: KeyValueStore, keys: APIKeyStore, fallbackModelID: String) {
        self.environment = environment
        self.store = store
        self.keys = keys
        hotkey = Self.load(KeyCombo.self, Keys.hotkey, from: store) ?? .default
        defaultModelID = Self.load(String.self, Keys.defaultModelID, from: store) ?? fallbackModelID
        responseLanguage = Self.load(ResponseLanguage.self, Keys.responseLanguage, from: store) ?? .automatic
        hasExplainedScreenPermission = Self.load(Bool.self, Keys.onboardingDone, from: store) ?? false
        saveHistory = Self.load(Bool.self, Keys.saveHistory, from: store) ?? true
        refreshConfiguredProviders()
    }

    /// The real app persists to UserDefaults + Keychain; demo mode keeps
    /// everything in memory and never touches the disk or the Keychain.
    public static func make(environment: AppEnvironment, fallbackModelID: String) -> SettingsStore {
        if environment.isDemo {
            return SettingsStore(environment: environment, store: InMemoryStore(), keys: InMemoryKeyStore(), fallbackModelID: fallbackModelID)
        }
        return SettingsStore(environment: environment, store: UserDefaultsStore(), keys: KeychainKeyStore(), fallbackModelID: fallbackModelID)
    }

    // MARK: API keys

    public func apiKey(for provider: Provider) -> String? {
        try? keys.key(for: provider)
    }

    public func setAPIKey(_ key: String?, for provider: Provider) throws {
        try keys.setKey(key, for: provider)
        refreshConfiguredProviders()
    }

    public func refreshConfiguredProviders() {
        configuredProviders = Set(Provider.allCases.filter { (try? keys.key(for: $0)) != nil })
    }

    // MARK: Persistence

    private func save<T: Encodable>(_ value: T, _ key: String) {
        store.setData(try? JSONEncoder().encode(value), forKey: key)
    }

    private static func load<T: Decodable>(_ type: T.Type, _ key: String, from store: KeyValueStore) -> T? {
        guard let data = store.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}
