import Foundation
import Testing
import LoupeLLM
@testable import LoupeHistory

@MainActor
@Suite struct HistoryStoreTests {
    func session(_ q: String, answer: String = "Respuesta") -> CaptureSession {
        CaptureSession(modelID: "claude-opus-5-5", messages: [
            ChatMessage(role: .user, text: q),
            ChatMessage(role: .assistant, text: answer),
        ])
    }

    @Test func recordsNewestFirstAndUpdatesInPlace() {
        let store = HistoryStore(backend: MemoryHistoryBackend())
        var a = session("A")
        let b = session("B")
        store.record(a, imagePNG: Data([1]))
        store.record(b, imagePNG: Data([2]))
        #expect(store.sessions.map(\.title) == ["B", "A"])
        a.messages.append(ChatMessage(role: .user, text: "otra"))
        store.record(a, imagePNG: Data([1]))
        #expect(store.sessions.map(\.title) == ["A", "B"])
        #expect(store.sessions.count == 2)
        #expect(store.imagePNG(for: b.id) == Data([2]))
    }

    @Test func respectsDisabledSetting() {
        let store = HistoryStore(backend: MemoryHistoryBackend(), isEnabled: { false })
        store.record(session("A"), imagePNG: Data([1]))
        #expect(store.sessions.isEmpty)
    }

    @Test func trimsToLimit() {
        let store = HistoryStore(backend: MemoryHistoryBackend())
        for i in 0..<(HistoryStore.limit + 5) { store.record(session("\(i)"), imagePNG: Data([1])) }
        #expect(store.sessions.count == HistoryStore.limit)
        #expect(store.sessions.first?.title == "\(HistoryStore.limit + 4)")
    }

    @Test func deletes() {
        let store = HistoryStore(backend: MemoryHistoryBackend())
        let a = session("A")
        store.record(a, imagePNG: Data([1]))
        store.record(session("B"), imagePNG: Data([2]))
        store.delete(a.id)
        #expect(store.sessions.map(\.title) == ["B"])
        #expect(store.imagePNG(for: a.id) == nil)
        store.deleteAll()
        #expect(store.sessions.isEmpty)
    }

    /// Uses a folder inside the project's build/ directory, removed afterwards.
    @Test func fileBackendRoundTrips() throws {
        let dir = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("build/test-history-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let backend = FileHistoryBackend(directory: dir)
        let a = session("¿Qué es?", answer: "## Un **gráfico**\nde barras")
        try backend.save(a, imagePNG: Data([9, 9]))
        let reloaded = HistoryStore(backend: FileHistoryBackend(directory: dir))
        #expect(reloaded.sessions.map(\.id) == [a.id])
        #expect(reloaded.sessions.first?.messages == a.messages)
        #expect(reloaded.imagePNG(for: a.id) == Data([9, 9]))
        #expect(reloaded.sessions.first?.preview == "Un gráfico")
        reloaded.delete(a.id)
        #expect(FileHistoryBackend(directory: dir).loadAll().isEmpty)
    }

    @Test func previewKeepsBoldAtLineStart() {
        let s = CaptureSession(modelID: "m", messages: [ChatMessage(role: .assistant, text: "**T4** fue el mejor.\n- otro")])
        #expect(s.preview == "T4 fue el mejor.")
        let list = CaptureSession(modelID: "m", messages: [ChatMessage(role: .assistant, text: "- uno")])
        #expect(list.preview == "uno")
    }
}
