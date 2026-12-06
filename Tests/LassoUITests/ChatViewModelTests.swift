import AppKit
import Testing
import LassoLLM
import LassoSettings
@testable import LassoUI

struct FailingClient: LLMClient {
    func stream(_ request: ChatRequest) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { $0.finish(throwing: LLMError.http(status: 500, message: "boom")) }
    }
}

@MainActor
@Suite struct ChatViewModelTests {
    func makeModel(_ client: LLMClient, demo: Bool = true) -> ChatViewModel {
        let settings = SettingsStore(environment: AppEnvironment(isDemo: demo), store: InMemoryStore(), keys: InMemoryKeyStore(), fallbackModelID: ModelCatalog.defaultModelID)
        return ChatViewModel(image: NSImage(size: NSSize(width: 10, height: 10)), imagePNG: Data([1]), settings: settings) { _ in client }
    }

    func waitUntilIdle(_ model: ChatViewModel) async {
        for _ in 0..<500 where model.isStreaming { try? await Task.sleep(for: .milliseconds(5)) }
    }

    @Test func conversationKeepsFollowUps() async {
        let model = makeModel(MockClient(delay: .zero))
        model.input = "¿Qué ves?"
        model.send()
        await waitUntilIdle(model)
        model.input = "¿Y T4?"
        model.send()
        await waitUntilIdle(model)
        #expect(model.messages.map(\.role) == [.user, .assistant, .user, .assistant])
        #expect(model.messages[3].text.contains("turno 2"))
        #expect(model.errorMessage == nil)
    }

    @Test func errorRestoresQuestionAndDropsEmptyReply() async {
        let model = makeModel(FailingClient())
        model.input = "hola"
        model.send()
        await waitUntilIdle(model)
        #expect(model.messages.isEmpty)
        #expect(model.input == "hola")
        #expect(model.errorMessage?.contains("boom") == true)
    }

    @Test func blankInputIsNotSent() {
        let model = makeModel(MockClient(delay: .zero))
        model.input = "   "
        #expect(!model.canSend)
        model.send()
        #expect(model.messages.isEmpty)
    }

    @Test func modelsWithoutKeyAreUnavailableOutsideDemo() {
        let model = makeModel(MockClient(), demo: false)
        #expect(!model.isAvailable(ModelCatalog.all[0]))
    }
}
