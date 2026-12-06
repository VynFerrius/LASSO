import Testing
import Carbon.HIToolbox
import LassoHotkey
@testable import LassoSettings

@MainActor
@Suite struct SettingsStoreTests {
    func makeStore(_ kv: KeyValueStore = InMemoryStore(), keys: APIKeyStore = InMemoryKeyStore()) -> SettingsStore {
        SettingsStore(environment: AppEnvironment(isDemo: true), store: kv, keys: keys, fallbackModelID: "fallback-model")
    }

    @Test func defaults() {
        let s = makeStore()
        #expect(s.hotkey == .default)
        #expect(s.defaultModelID == "fallback-model")
        #expect(s.responseLanguage == .automatic)
        #expect(s.hasExplainedScreenPermission == false)
        #expect(s.configuredProviders.isEmpty)
    }

    @Test func persistsPreferencesAcrossInstances() {
        let kv = InMemoryStore()
        let first = makeStore(kv)
        let combo = KeyCombo(keyCode: UInt32(kVK_ANSI_L), modifiers: UInt32(cmdKey | optionKey))
        first.hotkey = combo
        first.defaultModelID = "some-model"
        first.responseLanguage = .german
        first.hasExplainedScreenPermission = true

        let second = makeStore(kv)
        #expect(second.hotkey == combo)
        #expect(second.defaultModelID == "some-model")
        #expect(second.responseLanguage == .german)
        #expect(second.hasExplainedScreenPermission)
    }

    @Test func apiKeysUpdateConfiguredProviders() throws {
        let s = makeStore()
        try s.setAPIKey("  sk-test  ", for: .openai)
        #expect(s.configuredProviders == [.openai])
        #expect(s.apiKey(for: .openai) == "sk-test")
        try s.setAPIKey("", for: .openai)
        #expect(s.configuredProviders.isEmpty)
        #expect(s.apiKey(for: .openai) == nil)
    }

    @Test func demoFactoryNeverUsesKeychainOrDefaults() {
        let s = SettingsStore.make(environment: AppEnvironment(isDemo: true), fallbackModelID: "x")
        #expect(s.configuredProviders.isEmpty)
    }

    @Test func everyLanguageHasAnInstruction() {
        for lang in ResponseLanguage.allCases {
            #expect(lang.instruction.hasPrefix("Responde"))
            #expect(!lang.displayName.isEmpty)
        }
    }
}
