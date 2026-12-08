import Foundation
import Testing
import LoupeSettings
@testable import LoupeLLM

/// Replays canned lines; never touches the network.
struct FakeTransport: HTTPLineTransport {
    var status = 200
    var body: [String]
    let captured = Captured()

    final class Captured: @unchecked Sendable { var request: URLRequest? }

    func lines(for request: URLRequest) async throws -> (status: Int, lines: AsyncThrowingStream<String, Error>) {
        captured.request = request
        let body = body
        return (status, AsyncThrowingStream { c in body.forEach { c.yield($0) }; c.finish() })
    }
}

func collect(_ stream: AsyncThrowingStream<String, Error>) async throws -> String {
    var out = ""
    for try await chunk in stream { out += chunk }
    return out
}

func json(_ request: URLRequest?) throws -> [String: Any] {
    let body = try #require(request?.httpBody)
    return try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
}

let png = Data([0x89, 0x50, 0x4E, 0x47])

func chat(_ modelID: String, _ messages: [ChatMessage]) -> ChatRequest {
    ChatRequest(model: ModelCatalog.model(id: modelID)!, system: PromptBuilder.system(language: .spanish), imagePNG: png, messages: messages)
}

@Suite struct SSEParserTests {
    @Test func pairsEventWithData() {
        var p = SSEParser()
        #expect(p.feed("event: content_block_delta") == nil)
        #expect(p.feed("data: {\"a\":1}") == SSEEvent(event: "content_block_delta", data: "{\"a\":1}"))
        #expect(p.feed("data:{}") == SSEEvent(event: nil, data: "{}"))
    }

    @Test func ignoresCommentsAndBlankLines() {
        var p = SSEParser()
        #expect(p.feed(": ping") == nil)
        #expect(p.feed("") == nil)
        #expect(p.feed("data: x\r") == SSEEvent(event: nil, data: "x"))
    }
}

@Suite struct PromptTests {
    @Test func systemPromptStartsWithTheRequiredSentence() {
        let s = PromptBuilder.system(language: .english)
        #expect(s.hasPrefix("Responde únicamente sobre el contenido de la imagen."))
        #expect(s.contains("inglés"))
    }

    @Test func catalogHasBothProvidersAndValidDefault() {
        #expect(!ModelCatalog.models(for: .anthropic).isEmpty)
        #expect(!ModelCatalog.models(for: .openai).isEmpty)
        #expect(ModelCatalog.model(id: ModelCatalog.defaultModelID)?.provider == .anthropic)
        #expect(Set(ModelCatalog.all.map(\.id)).count == ModelCatalog.all.count)
    }
}

@Suite struct AnthropicClientTests {
    @Test func buildsMessagesRequestWithImageOnlyInFirstTurn() throws {
        let client = AnthropicClient(apiKey: "sk-ant-test", transport: FakeTransport(body: []))
        let req = try client.makeRequest(chat("claude-opus-5-5", [
            ChatMessage(role: .user, text: "¿Qué es esto?"),
            ChatMessage(role: .assistant, text: "Un gráfico."),
            ChatMessage(role: .user, text: "¿Y T4?"),
        ]))
        #expect(req.url == AnthropicClient.endpoint)
        #expect(req.value(forHTTPHeaderField: "x-api-key") == "sk-ant-test")
        #expect(req.value(forHTTPHeaderField: "anthropic-version") == "2026-10-21")
        #expect(req.value(forHTTPHeaderField: "anthropic-beta") == "server-side-fallback-2026-07-01")

        let body = try json(req)
        #expect(body["model"] as? String == "claude-opus-5-5")
        #expect(body["stream"] as? Bool == true)
        #expect(body["fallbacks"] as? String == "default")
        #expect((body["system"] as? String)?.hasPrefix(PromptBuilder.base) == true)
        let messages = try #require(body["messages"] as? [[String: Any]])
        #expect(messages.count == 3)
        let first = try #require(messages[0]["content"] as? [[String: Any]])
        #expect(first[0]["type"] as? String == "image")
        let source = try #require(first[0]["source"] as? [String: Any])
        #expect(source["data"] as? String == png.base64EncodedString())
        #expect(source["media_type"] as? String == "image/png")
        #expect(first[1]["text"] as? String == "¿Qué es esto?")
        #expect(messages[1]["role"] as? String == "assistant")
        #expect(messages[2]["content"] as? String == "¿Y T4?")
    }

    @Test func haikuHasNoFallbackBeta() throws {
        let req = try AnthropicClient(apiKey: "k", transport: FakeTransport(body: []))
            .makeRequest(chat("claude-haiku-5-5", [ChatMessage(role: .user, text: "hola")]))
        #expect(req.value(forHTTPHeaderField: "anthropic-beta") == nil)
        #expect(try json(req)["fallbacks"] == nil)
    }

    @Test func streamsTextDeltas() async throws {
        let transport = FakeTransport(body: [
            "event: message_start",
            #"data: {"type":"message_start","message":{"id":"msg_1"}}"#,
            "event: content_block_delta",
            #"data: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"Hola"}}"#,
            "event: ping", #"data: {"type":"ping"}"#,
            #"data: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":" mundo"}}"#,
            #"data: {"type":"message_delta","delta":{"stop_reason":"end_turn"}}"#,
            #"data: {"type":"message_stop"}"#,
        ])
        let text = try await collect(AnthropicClient(apiKey: "k", transport: transport).stream(chat("claude-opus-5-5", [ChatMessage(role: .user, text: "x")])))
        #expect(text == "Hola mundo")
    }

    @Test func surfacesRefusal() async {
        let transport = FakeTransport(body: [#"data: {"type":"message_delta","delta":{"stop_reason":"refusal","stop_details":{"category":"cyber"}}}"#])
        await #expect(throws: LLMError.refused("cyber")) {
            _ = try await collect(AnthropicClient(apiKey: "k", transport: transport).stream(chat("claude-opus-5-5", [ChatMessage(role: .user, text: "x")])))
        }
    }

    @Test func surfacesHTTPErrorMessage() async {
        let transport = FakeTransport(status: 401, body: [#"{"type":"error","error":{"type":"authentication_error","message":"invalid x-api-key"}}"#])
        await #expect(throws: LLMError.http(status: 401, message: "invalid x-api-key")) {
            _ = try await collect(AnthropicClient(apiKey: "bad", transport: transport).stream(chat("claude-opus-5-5", [ChatMessage(role: .user, text: "x")])))
        }
    }
}

@Suite struct OpenAIClientTests {
    @Test func buildsResponsesRequest() throws {
        let req = try OpenAIClient(apiKey: "sk-test", transport: FakeTransport(body: []))
            .makeRequest(chat("gpt-6.1-terra", [ChatMessage(role: .user, text: "¿Qué pone?")]))
        #expect(req.url == OpenAIClient.endpoint)
        #expect(req.value(forHTTPHeaderField: "authorization") == "Bearer sk-test")
        let body = try json(req)
        #expect(body["model"] as? String == "gpt-6.1-terra")
        #expect(body["store"] as? Bool == false)
        #expect((body["instructions"] as? String)?.hasPrefix(PromptBuilder.base) == true)
        let input = try #require(body["input"] as? [[String: Any]])
        let content = try #require(input[0]["content"] as? [[String: Any]])
        #expect(content[0]["type"] as? String == "input_text")
        #expect(content[1]["type"] as? String == "input_image")
        #expect((content[1]["image_url"] as? String)?.hasPrefix("data:image/png;base64,") == true)
    }

    @Test func streamsOutputTextDeltas() async throws {
        let transport = FakeTransport(body: [
            "event: response.created", #"data: {"type":"response.created"}"#,
            "event: response.output_text.delta", #"data: {"type":"response.output_text.delta","delta":"Ho"}"#,
            "event: response.output_text.delta", #"data: {"type":"response.output_text.delta","delta":"la"}"#,
            "event: response.completed", #"data: {"type":"response.completed"}"#,
        ])
        let text = try await collect(OpenAIClient(apiKey: "k", transport: transport).stream(chat("gpt-6-luna", [ChatMessage(role: .user, text: "x")])))
        #expect(text == "Hola")
    }

    @Test func surfacesFailure() async {
        let transport = FakeTransport(body: [#"data: {"type":"response.failed","response":{"error":{"message":"boom"}}}"#])
        await #expect(throws: LLMError.stream("boom")) {
            _ = try await collect(OpenAIClient(apiKey: "k", transport: transport).stream(chat("gpt-6-luna", [ChatMessage(role: .user, text: "x")])))
        }
    }
}

@Suite struct MockClientTests {
    @Test func streamsCannedAnswerMentioningQuestion() async throws {
        let text = try await collect(MockClient(delay: .zero).stream(chat("claude-opus-5-5", [ChatMessage(role: .user, text: "¿Qué ves?")])))
        #expect(text.contains("¿Qué ves?"))
        #expect(text.contains("T4"))
    }
}
