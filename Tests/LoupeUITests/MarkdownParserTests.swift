import Testing
@testable import LoupeUI

@Suite struct MarkdownParserTests {
    @Test func parsesCommonBlocks() {
        let md = """
        ### Título

        Un párrafo con **negrita**
        que sigue.

        - uno
        - dos

        1. primero
        2. segundo

        > cita

        ```swift
        let x = 1
        ```
        """
        #expect(MarkdownParser.parse(md) == [
            .heading(level: 3, text: "Título"),
            .paragraph("Un párrafo con **negrita**\nque sigue."),
            .bullets(["uno", "dos"]),
            .numbered(["primero", "segundo"]),
            .quote("cita"),
            .code(language: "swift", code: "let x = 1"),
        ])
    }

    @Test func unterminatedFenceKeepsStreamingCode() {
        #expect(MarkdownParser.parse("```\nlet a") == [.code(language: nil, code: "let a")])
    }

    @Test func hashWithoutSpaceIsNotAHeading() {
        #expect(MarkdownParser.parse("#hashtag") == [.paragraph("#hashtag")])
    }

    @Test func listDirectlyAfterParagraph() {
        #expect(MarkdownParser.parse("Lista:\n- a\n- b") == [.paragraph("Lista:"), .bullets(["a", "b"])])
    }

    @Test func inlineMarkdownFallsBackGracefully() {
        let s = MarkdownParser.inline("**hola** `x`")
        #expect(String(s.characters) == "hola x")
        #expect(String(MarkdownParser.inline("[roto").characters) == "[roto")
    }
}
