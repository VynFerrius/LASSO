import Foundation

/// OpenAI vision models via the Responses API (raw HTTPS + SSE).
public struct OpenAIClient: LLMClient {
    public static let endpoint = URL(string: "https://api.openai.com/v1/responses")!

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
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "authorization")

        var input: [[String: Any]] = []
        for (index, message) in chat.messages.enumerated() {
            if index == 0 && message.role == .user {
                input.append([
                    "role": "user",
                    "content": [
                        ["type": "input_text", "text": message.text],
                        ["type": "input_image", "image_url": chat.imagePNG.base64PNGDataURL, "detail": "auto"],
                    ],
                ])
            } else {
                input.append(["role": message.role.rawValue, "content": message.text])
            }
        }

        let body: [String: Any] = [
            "model": chat.model.id,
            "instructions": chat.system,
            "input": input,
            "stream": true,
            "store": false,
            "max_output_tokens": 32000,
        ]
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

    static func handle(_ event: SSEEvent) throws -> String? {
        guard let data = event.data.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = json["type"] as? String ?? event.event else { return nil }
        switch type {
        case "response.output_text.delta":
            return json["delta"] as? String
        case "response.refusal.delta":
            return json["delta"] as? String
        case "error":
            throw LLMError.stream(json["message"] as? String ?? "Error en el streaming")
        case "response.failed":
            let response = json["response"] as? [String: Any]
            let error = response?["error"] as? [String: Any]
            throw LLMError.stream(error?["message"] as? String ?? "La respuesta ha fallado")
        default:
            return nil
        }
    }
}
