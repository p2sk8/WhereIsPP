import Foundation
import Testing
@testable import WhereIsPPCore

@Suite("AIClient")
struct AIClientTests {
    @Test("Missing API key throws descriptive error")
    func missingAPIKeyThrows() {
        #expect(throws: AIClientError.missingAPIKey(.gemini)) {
            _ = try AIClient.buildRequest(
                provider: .gemini,
                model: "gemini-2.5-flash",
                apiKey: "   ",
                messages: [AIMessage(role: .user, content: "hi")]
            )
        }
    }

    @Test("Request headers and endpoints match each provider")
    func requestBuilding() throws {
        let messages = [AIMessage(role: .user, content: "Hello")]

        let geminiReq = try AIClient.buildRequest(provider: .gemini, model: "gemini-2.5-flash", apiKey: "gem-key", messages: messages)
        #expect(geminiReq.url?.absoluteString.contains("gemini-2.5-flash:streamGenerateContent?alt=sse") == true)
        #expect(geminiReq.value(forHTTPHeaderField: "x-goog-api-key") == "gem-key")

        let openaiReq = try AIClient.buildRequest(provider: .openai, model: "gpt-4o-mini", apiKey: "oa-key", messages: messages)
        #expect(openaiReq.url?.absoluteString == "https://api.openai.com/v1/chat/completions")
        #expect(openaiReq.value(forHTTPHeaderField: "Authorization") == "Bearer oa-key")

        let claudeReq = try AIClient.buildRequest(provider: .claude, model: "claude-sonnet-4-5", apiKey: "cl-key", messages: messages)
        #expect(claudeReq.url?.absoluteString == "https://api.anthropic.com/v1/messages")
        #expect(claudeReq.value(forHTTPHeaderField: "x-api-key") == "cl-key")
        #expect(claudeReq.value(forHTTPHeaderField: "anthropic-version") == "2023-06-01")
    }

    @Test("SSE chunk parsing works for Gemini, OpenAI, and Claude")
    func sseParsing() {
        let geminiChunk = #"{"candidates":[{"content":{"parts":[{"text":"Hello "}]}}]}"#
        #expect(AIClient.parseSSEPayload(geminiChunk, provider: .gemini) == "Hello ")

        let openaiChunk = #"{"choices":[{"delta":{"content":"world"}}]}"#
        #expect(AIClient.parseSSEPayload(openaiChunk, provider: .openai) == "world")
        #expect(AIClient.parseSSEPayload("[DONE]", provider: .openai) == nil)

        let claudeChunk = #"{"type":"content_block_delta","delta":{"type":"text_delta","text":"!"}}"#
        #expect(AIClient.parseSSEPayload(claudeChunk, provider: .claude) == "!")

        let claudeIgnored = #"{"type":"message_start","message":{}}"#
        #expect(AIClient.parseSSEPayload(claudeIgnored, provider: .claude) == nil)
    }

    @Test("Error message extractor handles structured JSON error responses")
    func errorExtraction() {
        let jsonErr = #"{"error":{"message":"Invalid API key provided"}}"#
        #expect(AIClient.extractErrorMessage(from: jsonErr) == "Invalid API key provided")
    }
}
