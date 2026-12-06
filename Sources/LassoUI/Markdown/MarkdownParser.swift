import Foundation

/// Block-level Markdown, enough for chat answers. Inline styling (bold,
/// italics, code, links) is handled by `AttributedString(markdown:)`.
public enum MarkdownBlock: Equatable {
    case heading(level: Int, text: String)
    case paragraph(String)
    case bullets([String])
    case numbered([String])
    case quote(String)
    case code(language: String?, code: String)
    case rule
}

public enum MarkdownParser {
    public static func parse(_ source: String) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        var paragraph: [String] = []
        var bullets: [String] = []
        var numbered: [String] = []
        var quote: [String] = []

        func flush() {
            if !paragraph.isEmpty { blocks.append(.paragraph(paragraph.joined(separator: "\n"))); paragraph = [] }
            if !bullets.isEmpty { blocks.append(.bullets(bullets)); bullets = [] }
            if !numbered.isEmpty { blocks.append(.numbered(numbered)); numbered = [] }
            if !quote.isEmpty { blocks.append(.quote(quote.joined(separator: "\n"))); quote = [] }
        }

        let lines = source.components(separatedBy: "\n")
        var i = 0
        while i < lines.count {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            // Fenced code (an unterminated fence runs to the end: streaming).
            if trimmed.hasPrefix("```") {
                flush()
                let lang = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                var code: [String] = []
                i += 1
                while i < lines.count, !lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                    code.append(lines[i])
                    i += 1
                }
                blocks.append(.code(language: lang.isEmpty ? nil : lang, code: code.joined(separator: "\n")))
                i += 1
                continue
            }

            if trimmed.isEmpty {
                flush()
            } else if let (level, text) = heading(trimmed) {
                flush()
                blocks.append(.heading(level: level, text: text))
            } else if trimmed == "---" || trimmed == "***" || trimmed == "___" {
                flush()
                blocks.append(.rule)
            } else if let item = strip(trimmed, pattern: #"^[-*+]\s+"#) {
                if bullets.isEmpty { flush() }
                bullets.append(item)
            } else if let item = strip(trimmed, pattern: #"^\d{1,3}[.)]\s+"#) {
                if numbered.isEmpty { flush() }
                numbered.append(item)
            } else if trimmed.hasPrefix(">") {
                if quote.isEmpty { flush() }
                quote.append(strip(trimmed, pattern: #"^>\s?"#) ?? "")
            } else if !bullets.isEmpty && line.hasPrefix("  ") {
                bullets[bullets.count - 1] += " " + trimmed // continuation line
            } else if !numbered.isEmpty && line.hasPrefix("  ") {
                numbered[numbered.count - 1] += " " + trimmed
            } else {
                if !bullets.isEmpty || !numbered.isEmpty || !quote.isEmpty { flush() }
                paragraph.append(trimmed)
            }
            i += 1
        }
        flush()
        return blocks
    }

    static func heading(_ line: String) -> (Int, String)? {
        let hashes = line.prefix { $0 == "#" }.count
        guard (1...6).contains(hashes), line.dropFirst(hashes).first == " " else { return nil }
        return (hashes, line.dropFirst(hashes + 1).trimmingCharacters(in: .whitespaces))
    }

    static func strip(_ line: String, pattern: String) -> String? {
        guard let range = line.range(of: pattern, options: .regularExpression) else { return nil }
        return String(line[range.upperBound...])
    }

    /// Inline Markdown → AttributedString (falls back to plain text).
    public static func inline(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }
}
