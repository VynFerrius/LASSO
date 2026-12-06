import AppKit
import LassoLLM
import LassoSettings
import SwiftUI

/// Builds representative views (with demo data) for README screenshots,
/// rendered off-screen by `Tools/lasso-snapshots`.
@MainActor
public enum Snapshots {
    public static func chat(image: NSImage, png: Data) -> NSView {
        let settings = demoSettings()
        let model = ChatViewModel(image: image, imagePNG: png, settings: settings) { _ in MockClient() }
        let request = ChatRequest(model: model.model, system: "", imagePNG: png,
                                  messages: [ChatMessage(role: .user, text: "¿Qué trimestre fue mejor?")])
        model.messages = [
            ChatMessage(role: .user, text: "¿Qué trimestre fue mejor?"),
            ChatMessage(role: .assistant, text: MockClient.answer(for: request)),
        ]
        model.input = "¿Y cuánto creció respecto a T3?"
        let view = ChatView(model: model, settings: settings, onOpenSettings: {}, onClose: {})
            .frame(width: 420, height: 620)
        return NSHostingView(rootView: view)
    }

    public static func settings() -> NSView {
        let settings = demoSettings()
        try? settings.setAPIKey("sk-ant-demo", for: .anthropic)
        return NSHostingView(rootView: SettingsView(settings: settings) { _ in })
    }

    public static func permission() -> NSView {
        NSHostingView(rootView: PermissionView(alreadyAsked: false, onContinue: {}, onOpenSettings: {}, onCancel: {})
            .background(Color(nsColor: .windowBackgroundColor)))
    }

    static func demoSettings() -> SettingsStore {
        SettingsStore(environment: AppEnvironment(isDemo: true), store: InMemoryStore(), keys: InMemoryKeyStore(),
                      fallbackModelID: ModelCatalog.defaultModelID)
    }
}
