import Combine
import Foundation
import LoupeSettings

/// Where history lives: files in Application Support for the app, memory
/// for demo mode and tests.
public protocol HistoryBackend: AnyObject {
    func loadAll() -> [CaptureSession]
    func save(_ session: CaptureSession, imagePNG: Data) throws
    func imagePNG(for id: UUID) -> Data?
    func delete(_ id: UUID) throws
}

public final class MemoryHistoryBackend: HistoryBackend {
    private var sessions: [UUID: CaptureSession] = [:]
    private var images: [UUID: Data] = [:]

    public init() {}

    public func loadAll() -> [CaptureSession] { Array(sessions.values) }

    public func save(_ session: CaptureSession, imagePNG: Data) throws {
        sessions[session.id] = session
        images[session.id] = imagePNG
    }

    public func imagePNG(for id: UUID) -> Data? { images[id] }

    public func delete(_ id: UUID) throws {
        sessions[id] = nil
        images[id] = nil
    }
}

/// `<directory>/<id>.json` + `<id>.png` per capture.
public final class FileHistoryBackend: HistoryBackend {
    public let directory: URL
    private let fm = FileManager.default

    public init(directory: URL) {
        self.directory = directory
    }

    /// ~/Library/Application Support/<bundle id>/History
    public static func defaultDirectory(bundleID: String) -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent(bundleID, isDirectory: true).appendingPathComponent("History", isDirectory: true)
    }

    private func jsonURL(_ id: UUID) -> URL { directory.appendingPathComponent("\(id.uuidString).json") }
    private func pngURL(_ id: UUID) -> URL { directory.appendingPathComponent("\(id.uuidString).png") }

    public func loadAll() -> [CaptureSession] {
        guard let files = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return files
            .filter { $0.pathExtension == "json" }
            .compactMap { try? decoder.decode(CaptureSession.self, from: Data(contentsOf: $0)) }
    }

    public func save(_ session: CaptureSession, imagePNG: Data) throws {
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(session).write(to: jsonURL(session.id), options: .atomic)
        if !fm.fileExists(atPath: pngURL(session.id).path) {
            try imagePNG.write(to: pngURL(session.id), options: .atomic)
        }
    }

    public func imagePNG(for id: UUID) -> Data? {
        try? Data(contentsOf: pngURL(id))
    }

    public func delete(_ id: UUID) throws {
        for url in [jsonURL(id), pngURL(id)] where fm.fileExists(atPath: url.path) {
            try fm.removeItem(at: url)
        }
    }
}

/// Past captures, newest first.
@MainActor
public final class HistoryStore: ObservableObject {
    public static let limit = 100

    @Published public private(set) var sessions: [CaptureSession] = []
    private let backend: HistoryBackend
    private let isEnabled: () -> Bool

    public init(backend: HistoryBackend, isEnabled: @escaping () -> Bool = { true }) {
        self.backend = backend
        self.isEnabled = isEnabled
        sessions = backend.loadAll().sorted { $0.updatedAt > $1.updatedAt }
    }

    /// Files for the app; memory only in demo mode (nothing touches disk).
    public static func make(environment: AppEnvironment, bundleID: String, isEnabled: @escaping () -> Bool) -> HistoryStore {
        if environment.isDemo {
            return HistoryStore(backend: MemoryHistoryBackend(), isEnabled: isEnabled)
        }
        return HistoryStore(backend: FileHistoryBackend(directory: FileHistoryBackend.defaultDirectory(bundleID: bundleID)), isEnabled: isEnabled)
    }

    /// Inserts or updates a session and moves it to the top.
    public func record(_ session: CaptureSession, imagePNG: Data) {
        guard isEnabled(), !session.messages.isEmpty else { return }
        var updated = session
        updated.updatedAt = Date()
        sessions.removeAll { $0.id == session.id }
        sessions.insert(updated, at: 0)
        try? backend.save(updated, imagePNG: imagePNG)
        while sessions.count > Self.limit, let oldest = sessions.popLast() {
            try? backend.delete(oldest.id)
        }
    }

    public func imagePNG(for id: UUID) -> Data? {
        backend.imagePNG(for: id)
    }

    public func delete(_ id: UUID) {
        sessions.removeAll { $0.id == id }
        try? backend.delete(id)
    }

    public func deleteAll() {
        for session in sessions { try? backend.delete(session.id) }
        sessions.removeAll()
    }
}
