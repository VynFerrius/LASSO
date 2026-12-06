import Foundation

/// The language the model is asked to answer in.
public enum ResponseLanguage: String, CaseIterable, Codable, Identifiable, Sendable {
    case automatic = "auto"
    case spanish = "es"
    case english = "en"
    case french = "fr"
    case german = "de"
    case italian = "it"
    case portuguese = "pt"
    case japanese = "ja"
    case chinese = "zh"

    public var id: String { rawValue }

    /// Shown in Settings.
    public var displayName: String {
        switch self {
        case .automatic: "Igual que la pregunta"
        case .spanish: "Español"
        case .english: "English"
        case .french: "Français"
        case .german: "Deutsch"
        case .italian: "Italiano"
        case .portuguese: "Português"
        case .japanese: "日本語"
        case .chinese: "中文"
        }
    }

    /// The sentence appended to the system prompt.
    public var instruction: String {
        switch self {
        case .automatic: "Responde en el mismo idioma en que se formula la pregunta."
        case .spanish: "Responde siempre en español."
        case .english: "Responde siempre en inglés (English)."
        case .french: "Responde siempre en francés (Français)."
        case .german: "Responde siempre en alemán (Deutsch)."
        case .italian: "Responde siempre en italiano."
        case .portuguese: "Responde siempre en portugués (Português)."
        case .japanese: "Responde siempre en japonés (日本語)."
        case .chinese: "Responde siempre en chino (中文)."
        }
    }
}
