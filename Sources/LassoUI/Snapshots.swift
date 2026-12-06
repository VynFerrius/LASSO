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
        model.input = ""
        // Approximates the glass panel over a dark desktop for the README.
        let actions = ChatActions(openSettings: {}, newCapture: {}, showHistory: {})
        let view = ChatView(model: model, settings: settings, actions: actions, onClose: {})
            .background(
                RoundedRectangle(cornerRadius: ChatPanel.cornerRadius, style: .continuous)
                    .fill(Color(white: 0.16).opacity(0.92))
            )
            .padding(28)
            .background(LinearGradient(colors: [Color(red: 0.20, green: 0.22, blue: 0.30), Color(red: 0.09, green: 0.10, blue: 0.14)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing))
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
