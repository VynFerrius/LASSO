import Foundation

/// Claude via the Messages API (raw HTTPS + SSE; there is no official Swift SDK).
public struct AnthropicClient: LLMClient {
    public static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    public static let apiVersion = "2026-10-21"
    /// Models that accept the server-side refusal fallback (`fallbacks: "default"`).
    static let fallbackModels: Set<String> = ["claude-opus-5-5", "claude-sonnet-5-5", "claude-fable-5-2"]
    static let fallbackBeta = "server-side-fallback-2026-07-01"

    let apiKey: String
    let transport: HTTPLineTransport

    public init(apiKey: String, transport: HTTPLineTransport = URLSessionTransport()) {
        self.apiKey = apiKey
        self.transport = transport
    }

    public func makeRequest(_ chat: ChatRequest) throws -> URLRequest {
        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 600
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue(Self.apiVersion, forHTTPHeaderField: "anthropic-version")

        var messages: [[String: Any]] = []
        for (index, message) in chat.messages.enumerated() {
            if index == 0 && message.role == .user {
                messages.append([
                    "role": "user",
                    "content": [
                        ["type": "image", "source": ["type": "base64", "media_type": "image/png", "data": chat.imagePNG.base64EncodedString()]],
                        ["type": "text", "text": message.text],
                    ],
                ])
            } else {
                messages.append(["role": message.role.rawValue, "content": message.text])
            }
        }

        var body: [String: Any] = [
            "model": chat.model.id,
            "max_tokens": 32000,
            "stream": true,
            "system": chat.system,
            "messages": messages,
        ]
        if Self.fallbackModels.contains(chat.model.id) {
            request.setValue(Self.fallbackBeta, forHTTPHeaderField: "anthropic-beta")
            body["fallbacks"] = "default"
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        return request
    }

    public func stream(_ chat: ChatRequest) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let (status, lines) = try await transport.lines(for: makeRequest(chat))
                    guard (200..<300).contains(status) else {
                        throw LLMError.http(status: status, message: await HTTPErrorBody.message(from: lines))
                    }
                    var parser = SSEParser()
                    for try await line in lines {
                        guard let event = parser.feed(line) else { continue }
                        if let text = try Self.handle(event) { continuation.yield(text) }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Returns text to append, nil to ignore, or throws on error/refusal.
    static func handle(_ event: SSEEvent) throws -> String? {
        guard let data = event.data.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = json["type"] as? String else { return nil }
        switch type {
        case "content_block_delta":
            let delta = json["delta"] as? [String: Any]
            guard delta?["type"] as? String == "text_delta" else { return nil }
            return delta?["text"] as? String
        case "message_delta":
            let delta = json["delta"] as? [String: Any]
            if delta?["stop_reason"] as? String == "refusal" {
                let details = delta?["stop_details"] as? [String: Any]
                throw LLMError.refused(details?["category"] as? String)
            }
            return nil
        case "error":
            let error = json["error"] as? [String: Any]
            throw LLMError.stream(error?["message"] as? String ?? "Error en el streaming")
        default:
            return nil
        }
    }
}
