import Foundation
import LassoSettings

/// A selectable model.
public struct ModelOption: Identifiable, Hashable, Sendable {
    public let id: String
    public let displayName: String
    public let provider: Provider
    public let detail: String
}

/// Vision-capable models offered in the picker.
///
/// IDs checked against the official docs on 2026-12-06:
///  • Anthropic — https://platform.claude.com/docs/en/about-claude/models/overview
///  • OpenAI    — https://developers.openai.com/api/docs/models
/// Update this list when new models ship.
public enum ModelCatalog {
    public static let all: [ModelOption] = [
        ModelOption(id: "claude-opus-5-5", displayName: "Claude Opus 5.5", provider: .anthropic, detail: "Equilibrio entre calidad y coste"),
        ModelOption(id: "claude-sonnet-5-5", displayName: "Claude Sonnet 5.5", provider: .anthropic, detail: "Rápido y capaz"),
        ModelOption(id: "claude-haiku-5-5", displayName: "Claude Haiku 5.5", provider: .anthropic, detail: "El más rápido y barato"),
        ModelOption(id: "claude-fable-5-2", displayName: "Claude Fable 5.2", provider: .anthropic, detail: "El más capaz"),
        ModelOption(id: "gpt-6.2-astra", displayName: "GPT-6.2 Astra", provider: .openai, detail: "Insignia de OpenAI"),
        ModelOption(id: "gpt-6.2-sol", displayName: "GPT-6.2 Sol", provider: .openai, detail: "Equilibrio entre calidad y coste"),
        ModelOption(id: "gpt-6.1-terra", displayName: "GPT-6.1 Terra", provider: .openai, detail: "Rápido, pensado para razonamiento visual"),
        ModelOption(id: "gpt-6-luna", displayName: "GPT-6 Luna", provider: .openai, detail: "El más rápido y barato"),
    ]

    public static let defaultModelID = "claude-opus-5-5"

    public static func model(id: String) -> ModelOption? {
        all.first { $0.id == id }
    }

    public static func models(for provider: Provider) -> [ModelOption] {
        all.filter { $0.provider == provider }
    }
}

/// One turn of the conversation about a capture.
public struct ChatMessage: Identifiable, Equatable, Sendable, Codable {
    public enum Role: String, Sendable, Codable { case user, assistant }
    public let id: UUID
    public let role: Role
    public var text: String

    public init(id: UUID = UUID(), role: Role, text: String) {
        self.id = id
        self.role = role
        self.text = text
    }
}

/// Everything a model receives: the cropped image, the conversation and the
/// system prompt. Nothing else (no screen context, no metadata).
public struct ChatRequest: Sendable {
    public let model: ModelOption
    public let system: String
    /// PNG bytes of the cropped region; attached to the first user turn.
    public let imagePNG: Data
    public let messages: [ChatMessage]

    public init(model: ModelOption, system: String, imagePNG: Data, messages: [ChatMessage]) {
        self.model = model
        self.system = system
        self.imagePNG = imagePNG
        self.messages = messages
    }
}

public enum PromptBuilder {
    public static let base = "Responde únicamente sobre el contenido de la imagen."

    public static func system(language: ResponseLanguage) -> String {
        "\(base) \(language.instruction)"
    }
}

public enum LLMError: LocalizedError, Equatable {
    case missingAPIKey(Provider)
    case http(status: Int, message: String)
    case refused(String?)
    case stream(String)

    public var errorDescription: String? {
        switch self {
        case .missingAPIKey(let p): "Falta la API key de \(p.displayName). Añádela en Ajustes."
        case .http(let status, let message): "Error \(status): \(message)"
        case .refused(let detail): "El modelo ha rechazado la petición" + (detail.map { " (\($0))" } ?? ".")
        case .stream(let message): message
        }
    }
}

/// Streams the assistant's reply as text chunks.
public protocol LLMClient: Sendable {
    func stream(_ request: ChatRequest) -> AsyncThrowingStream<String, Error>
}
