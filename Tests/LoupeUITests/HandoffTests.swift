import Foundation
import Testing
import LoupeLLM
import LoupeSettings
@testable import LoupeUI

@MainActor
struct HandoffTests {
    @Test func promptIncludesConversationAndIsBounded() {
        let messages = [ChatMessage(role: .user, text: "¿Qué es?"), ChatMessage(role: .assistant, text: "Un gráfico.")]
        let text = Handoff.prompt(for: messages, assistantName: "Claude")
        #expect(text.contains("**Yo:** ¿Qué es?"))
        #expect(text.contains("**Claude:** Un gráfico."))
        let long = [ChatMessage(role: .assistant, text: String(repeating: "a", count: 20_000))]
        #expect(Handoff.prompt(for: long, assistantName: "ChatGPT").count <= Handoff.maxPromptLength + 1)
    }

    @Test func urlsTargetTheRightApp() throws {
        let desktop = try #require(Handoff.url(for: .anthropic, prompt: "hola mundo", claudeDesktopInstalled: true))
        #expect(desktop.absoluteString.hasPrefix("claude://claude.ai/new?q="))
        let web = try #require(Handoff.url(for: .anthropic, prompt: "x", claudeDesktopInstalled: false))
        #expect(web.host == "claude.ai")
        let gpt = try #require(Handoff.url(for: .openai, prompt: "a&b", claudeDesktopInstalled: false))
        #expect(gpt.host == "chatgpt.com")
        #expect(URLComponents(url: gpt, resolvingAgainstBaseURL: false)?.queryItems?.first?.value == "a&b")
    }
}
