import AppKit
import LoupeHistory
import LoupeLLM
import LoupeSettings
import SwiftUI

/// Builds representative views (with demo data) for README screenshots,
/// rendered off-screen by `Tools/loupe-snapshots`.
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
        let actions = ChatActions(openSettings: {}, newCapture: {}, openSession: { _ in })
        let view = ChatView(model: model, settings: settings, actions: actions, onShowHistory: {})
            .frame(width: ChatPanel.width)
            .background(
                RoundedRectangle(cornerRadius: ChatPanel.cornerRadius, style: .continuous)
                    .fill(Color(white: 0.30).opacity(0.55))   // stand-in for the blur
            )
            .glassEdge()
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

    public static func history(png: Data) -> NSView {
        let settings = demoSettings()
        let history = HistoryStore(backend: MemoryHistoryBackend())
        let samples: [(String, String, TimeInterval)] = [
            ("¿Qué trimestre fue mejor?", "**T4** fue el mejor trimestre: el más alto del gráfico.", -120),
            ("Traduce este párrafo", "Here is the translation of the paragraph…", -3600 * 3),
            ("¿Qué error muestra la consola?", "El error es `TypeError: undefined is not a function`…", -86400 * 2),
        ]
        for (q, a, t) in samples.reversed() {
            let date = Date().addingTimeInterval(t)
            history.record(CaptureSession(createdAt: date, updatedAt: date, modelID: ModelCatalog.defaultModelID,
                                          messages: [ChatMessage(role: .user, text: q), ChatMessage(role: .assistant, text: a)]),
                           imagePNG: png)
        }
        let actions = ChatActions(openSettings: {}, newCapture: {}, openSession: { _ in })
        let state = ChatPanelState(model: nil, showingHistory: true)
        let view = ChatPanelRoot(state: state, settings: settings, history: history, actions: actions,
                                 onClose: {}, onHeightChange: { _ in })
            .background(RoundedRectangle(cornerRadius: ChatPanel.cornerRadius, style: .continuous)
                .fill(Color(white: 0.30).opacity(0.55)))
            .padding(28)
            .background(LinearGradient(colors: [Color(red: 0.20, green: 0.22, blue: 0.30), Color(red: 0.09, green: 0.10, blue: 0.14)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing))
            .environment(\.colorScheme, .dark)
        return NSHostingView(rootView: view)
    }

    static func demoSettings() -> SettingsStore {
        SettingsStore(environment: AppEnvironment(isDemo: true), store: InMemoryStore(), keys: InMemoryKeyStore(),
                      fallbackModelID: ModelCatalog.defaultModelID)
    }
}
