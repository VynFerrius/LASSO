import AppKit
import LassoLLM
import LassoSettings

/// "Continue in Claude / ChatGPT": neither app has an API to write into its
/// history, so LASSO opens the app with the conversation pre-filled in the
/// prompt box and puts the capture on the clipboard to paste with ⌘V.
/// Sending it there creates the conversation in that app's history.
@MainActor
public enum Handoff {
    /// Prompt text is truncated so the link stays within the apps' limits.
    static let maxPromptLength = 6000

    public static func appName(for provider: Provider) -> String {
        switch provider {
        case .anthropic: "Claude"
        case .openai: "ChatGPT"
        }
    }

    /// Text handed to the other app.
    public static func prompt(for messages: [ChatMessage], assistantName: String) -> String {
        var text = "Te paso una conversación sobre una captura de pantalla (la imagen está en el portapapeles, pégala con ⌘V). Continúa a partir de aquí.\n\n"
        for message in messages where !message.text.isEmpty {
            let who = message.role == .user ? "Yo" : assistantName
            text += "**\(who):** \(message.text)\n\n"
        }
        if text.count > maxPromptLength {
            text = String(text.prefix(maxPromptLength)) + "…"
        }
        return text
    }

    /// Deep link: Claude Desktop's documented `claude://claude.ai/new?q=` when
    /// installed, else the web apps.
    public static func url(for provider: Provider, prompt: String, claudeDesktopInstalled: Bool) -> URL? {
        var components: URLComponents?
        switch provider {
        case .anthropic:
            components = URLComponents(string: claudeDesktopInstalled ? "claude://claude.ai/new" : "https://claude.ai/new")
        case .openai:
            components = URLComponents(string: "https://chatgpt.com/")
        }
        components?.queryItems = [URLQueryItem(name: "q", value: prompt)]
        return components?.url
    }

    static var claudeDesktopInstalled: Bool {
        guard let probe = URL(string: "claude://claude.ai/new") else { return false }
        return NSWorkspace.shared.urlForApplication(toOpen: probe) != nil
    }

    /// Copies the image, opens the app. Returns a confirmation message.
    @discardableResult
    public static func continueConversation(provider: Provider, messages: [ChatMessage], imagePNG: Data) -> String {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setData(imagePNG, forType: .png)

        let name = appName(for: provider)
        let text = prompt(for: messages, assistantName: name)
        if let url = url(for: provider, prompt: text, claudeDesktopInstalled: provider == .anthropic && claudeDesktopInstalled) {
            NSWorkspace.shared.open(url)
        }
        return "Abriendo \(name)… La captura está copiada: pégala con ⌘V"
    }
}
