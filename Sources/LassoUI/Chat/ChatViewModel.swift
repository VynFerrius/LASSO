import AppKit
import LassoLLM
import LassoSettings

/// State of one floating chat about one capture.
@MainActor
public final class ChatViewModel: ObservableObject {
    public let image: NSImage
    public let imagePNG: Data

    @Published public var messages: [ChatMessage] = []
    @Published public var input = ""
    @Published public var modelID: String
    @Published public private(set) var isStreaming = false
    @Published public var errorMessage: String?

    let settings: SettingsStore
    private let makeClient: (ModelOption) throws -> LLMClient
    private var task: Task<Void, Never>?

    public init(image: NSImage, imagePNG: Data, settings: SettingsStore, makeClient: @escaping (ModelOption) throws -> LLMClient) {
        self.image = image
        self.imagePNG = imagePNG
        self.settings = settings
        self.makeClient = makeClient
        modelID = ModelCatalog.model(id: settings.defaultModelID) != nil ? settings.defaultModelID : ModelCatalog.defaultModelID
    }

    public var model: ModelOption {
        ModelCatalog.model(id: modelID) ?? ModelCatalog.model(id: ModelCatalog.defaultModelID)!
    }

    public var canSend: Bool {
        !isStreaming && !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Whether the provider of a model has a key (always true in demo mode).
    public func isAvailable(_ option: ModelOption) -> Bool {
        settings.environment.isDemo || settings.configuredProviders.contains(option.provider)
    }

    public func send() {
        guard canSend else { return }
        let question = input.trimmingCharacters(in: .whitespacesAndNewlines)
        input = ""
        errorMessage = nil
        messages.append(ChatMessage(role: .user, text: question))
        let history = messages
        let request = ChatRequest(
            model: model,
            system: PromptBuilder.system(language: settings.responseLanguage),
            imagePNG: imagePNG,
            messages: history
        )
        let client: LLMClient
        do {
            client = try makeClient(model)
        } catch {
            errorMessage = error.localizedDescription
            return
        }
        let reply = ChatMessage(role: .assistant, text: "")
        messages.append(reply)
        isStreaming = true
        task = Task { [weak self] in
            do {
                for try await chunk in client.stream(request) {
                    self?.append(chunk, to: reply.id)
                }
            } catch is CancellationError {
            } catch {
                self?.errorMessage = error.localizedDescription
            }
            self?.finishStreaming(reply.id)
        }
    }

    public func stop() {
        task?.cancel()
        task = nil
    }

    private func append(_ chunk: String, to id: UUID) {
        guard let i = messages.firstIndex(where: { $0.id == id }) else { return }
        messages[i].text += chunk
    }

    private func finishStreaming(_ id: UUID) {
        isStreaming = false
        task = nil
        // Drop an empty assistant turn (error before any text) so the next
        // request doesn't send an empty message.
        if let i = messages.firstIndex(where: { $0.id == id }), messages[i].text.isEmpty {
            messages.remove(at: i)
            if let last = messages.last, last.role == .user {
                input = last.text
                messages.removeLast()
            }
        }
    }
}
