import Foundation

/// One Server-Sent Event (only the fields LASSO needs).
public struct SSEEvent: Equatable, Sendable {
    public let event: String?
    public let data: String
}

/// Line-based SSE parser. `URLSession.AsyncBytes.lines` drops blank lines,
/// so events are dispatched on each `data:` line rather than on the blank
/// separator. Both Anthropic and OpenAI send single-line JSON data.
public struct SSEParser {
    private var pendingEvent: String?

    public init() {}

    public mutating func feed(_ rawLine: String) -> SSEEvent? {
        let line = rawLine.hasSuffix("\r") ? String(rawLine.dropLast()) : rawLine
        if line.isEmpty { pendingEvent = nil; return nil }
        if line.hasPrefix(":") { return nil } // comment / keep-alive
        if let value = Self.value(of: "event", in: line) {
            pendingEvent = value
            return nil
        }
        if let value = Self.value(of: "data", in: line) {
            defer { pendingEvent = nil }
            return SSEEvent(event: pendingEvent, data: value)
        }
        return nil
    }

    private static func value(of field: String, in line: String) -> String? {
        guard line.hasPrefix(field + ":") else { return nil }
        var v = line.dropFirst(field.count + 1)
        if v.first == " " { v = v.dropFirst() }
        return String(v)
    }
}

/// Abstracts the network so clients can be tested with canned streams.
public protocol HTTPLineTransport: Sendable {
    /// Returns the HTTP status and the body as lines. For non-2xx responses
    /// the lines are the error body.
    func lines(for request: URLRequest) async throws -> (status: Int, lines: AsyncThrowingStream<String, Error>)
}

public struct URLSessionTransport: HTTPLineTransport {
    let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func lines(for request: URLRequest) async throws -> (status: Int, lines: AsyncThrowingStream<String, Error>) {
        let (bytes, response) = try await session.bytes(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let stream = AsyncThrowingStream<String, Error> { continuation in
            let task = Task {
                do {
                    for try await line in bytes.lines { continuation.yield(line) }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
        return (status, stream)
    }
}

enum HTTPErrorBody {
    /// Extracts a readable message from an Anthropic/OpenAI error body.
    static func message(from lines: AsyncThrowingStream<String, Error>) async -> String {
        var body = ""
        do { for try await line in lines { body += line } } catch {}
        if let data = body.data(using: .utf8),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let error = json["error"] as? [String: Any],
           let message = error["message"] as? String {
            return message
        }
        return body.isEmpty ? "sin detalles" : String(body.prefix(300))
    }
}

extension Data {
    var base64PNGDataURL: String { "data:image/png;base64," + base64EncodedString() }
}
