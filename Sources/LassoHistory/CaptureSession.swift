import Foundation
import LassoLLM

/// One capture and the conversation about it.
public struct CaptureSession: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let createdAt: Date
    public var updatedAt: Date
    public var modelID: String
    public var messages: [ChatMessage]

    public init(id: UUID = UUID(), createdAt: Date = Date(), updatedAt: Date = Date(), modelID: String, messages: [ChatMessage]) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.modelID = modelID
        self.messages = messages
    }

    /// The first question.
    public var title: String {
        messages.first { $0.role == .user }?.text ?? "Captura"
    }

    /// First line of the latest answer, without Markdown markers.
    public var preview: String {
        guard let answer = messages.last(where: { $0.role == .assistant })?.text else { return "" }
        let line = answer
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty && !$0.hasPrefix("```") } ?? ""
        return line
            .replacingOccurrences(of: #"^(#+|[-*+>]|\d+[.)])\s*"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "`", with: "")
    }
}
