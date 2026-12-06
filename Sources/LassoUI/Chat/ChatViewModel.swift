import AppKit
import LassoLLM
import LassoSettings

/// State of one floating chat about one capture.
@MainActor
public final class ChatViewModel: ObservableObject {
    public let id: UUID
    public let createdAt: Date
    public let image: NSImage
    public let imagePNG: Data
    /// Called after each completed answer (used to save history).
    public var onTurnFinished: ((ChatViewModel) -> Void)?
    /// Short-lived confirmation shown in the panel footer.
    @Published public var notice: String?

    @Published public var messages: [ChatMessage] = []
    @Published public var input = ""
    @Published public var modelID: String
    @Published public private(set) var isStreaming = false
    @Published public var errorMessage: String?

    let settings: SettingsStore
    private let makeClient: (ModelOption) throws -> LLMClient
    private var task: Task<Void, Never>?

    public init(image: NSImage, imagePNG: Data, settings: SettingsStore,
                id: UUID = UUID(), createdAt: Date = Date(), messages: [ChatMessage] = [], modelID: String? = nil,
                makeClient: @escaping (ModelOption) throws -> LLMClient) {
        self.id = id
        self.createdAt = createdAt
        self.image = image
        self.imagePNG = imagePNG
        self.settings = settings
        self.makeClient = makeClient
        self.messages = messages
        let preferred = modelID ?? settings.defaultModelID
        self.modelID = ModelCatalog.model(id: preferred) != nil ? preferred : ModelCatalog.defaultModelID
    }

    /// True once at least one answer has arrived.
    public var hasAnswer: Bool {
        messages.contains { $0.role == .assistant && !$0.text.isEmpty }
    }

    public func showNotice(_ text: String) {
        notice = text
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(5))
            if self?.notice == text { self?.notice = nil }
        }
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
        if let reply = messages.first(where: { $0.id == id }), !reply.text.isEmpty {
            onTurnFinished?(self)
        }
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
