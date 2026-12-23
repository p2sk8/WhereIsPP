import Foundation
import Testing
@testable import WhereIsPPCore

@Suite("InMyLifeMCP")
struct InMyLifeMCPTests {
    @Test("URL helper normalizes base URLs and builds RFC 9728 metadata URL")
    func urlNormalization() {
        #expect(
            InMyLifeURLHelper.mcpEndpoint(from: "in-my-life.example.com")?.absoluteString
                == "https://in-my-life.example.com/mcp"
        )
        #expect(
            InMyLifeURLHelper.mcpEndpoint(from: "https://in-my-life.example.com/")?.absoluteString
                == "https://in-my-life.example.com/mcp"
        )
        #expect(
            InMyLifeURLHelper.mcpEndpoint(from: "https://in-my-life.example.com/mcp")?.absoluteString
                == "https://in-my-life.example.com/mcp"
        )
        #expect(InMyLifeURLHelper.mcpEndpoint(from: "   ") == nil)

        let endpoint = InMyLifeURLHelper.mcpEndpoint(from: "https://in-my-life.example.com")!
        #expect(
            InMyLifeURLHelper.resourceMetadataURL(for: endpoint)?.absoluteString
                == "https://in-my-life.example.com/.well-known/oauth-protected-resource/mcp"
        )
    }

    @Test("PKCE S256 challenge matches RFC 7636 test vector")
    func pkceChallenge() {
        // RFC 7636 Appendix B test vector
        let verifier = "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"
        let pair = PKCEPair.from(verifier: verifier)
        #expect(pair.challenge == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
    }

    @Test("LearnWordInput parses bare words and optional meaning separators")
    func learnInputParsing() {
        #expect(LearnWordInput.parse("ephemeral") == LearnWordInput(word: "ephemeral", meaning: nil))
        #expect(
            LearnWordInput.parse("ephemeral - lasting a very short time")
                == LearnWordInput(word: "ephemeral", meaning: "lasting a very short time")
        )
        #expect(
            LearnWordInput.parse("serendipity: happy accident")
                == LearnWordInput(word: "serendipity", meaning: "happy accident")
        )
        #expect(LearnWordInput.parse("   ") == nil)
    }

    @Test("MCP client builds valid JSON-RPC tools/call request")
    func buildToolCallRequest() throws {
        let endpoint = URL(string: "https://app.test/mcp")!
        let req = try InMyLifeMCPClient.buildToolCallRequest(
            endpoint: endpoint,
            accessToken: "tok-123",
            toolName: "find_words",
            arguments: ["search": "apple", "limit": 5]
        )
        #expect(req.httpMethod == "POST")
        #expect(req.value(forHTTPHeaderField: "Authorization") == "Bearer tok-123")
        #expect(req.value(forHTTPHeaderField: "Accept") == "application/json, text/event-stream")

        let body = try JSONSerialization.jsonObject(with: try #require(req.httpBody)) as? [String: Any]
        #expect(body?["jsonrpc"] as? String == "2.0")
        #expect(body?["method"] as? String == "tools/call")
        let params = body?["params"] as? [String: Any]
        #expect(params?["name"] as? String == "find_words")
    }

    @Test("MCP response extractor handles both direct JSON and SSE streams")
    func responseExtraction() throws {
        let innerJSON = #"{"total":1,"words":[{"word":"ephemeral","meaning":"lasting a short time","thai":"ชั่วคราว","rank":4200,"status":"learning","note":"from book","percent_to_known":38,"next_review":"2026-12-25T00:00:00.000Z"}]}"#
        let escapedInner = innerJSON.replacingOccurrences(of: "\"", with: "\\\"")

        // Direct JSON
        let direct = #"{"jsonrpc":"2.0","id":1,"result":{"content":[{"type":"text","text":"\#(escapedInner)"}]}}"#
        let extractedDirect = try InMyLifeMCPClient.extractToolText(from: Data(direct.utf8), contentType: "application/json")
        let decoded = try JSONDecoder().decode(FindWordsResponse.self, from: Data(extractedDirect.utf8))
        #expect(decoded.total == 1)
        #expect(decoded.words.first?.word == "ephemeral")
        #expect(decoded.words.first?.thai == "ชั่วคราว")
        #expect(decoded.words.first?.status == .learning)
        #expect(decoded.words.first?.percentToKnown == 38)

        // SSE stream
        let sse = "event: message\ndata: \(direct)\n\n"
        let extractedSSE = try InMyLifeMCPClient.extractToolText(from: Data(sse.utf8), contentType: "text/event-stream")
        #expect(extractedSSE == innerJSON)

        // ToolError propagation
        let errResp = #"{"jsonrpc":"2.0","id":1,"result":{"isError":true,"content":[{"type":"text","text":"\"foo\" is not in the word lists."}]}}"#
        #expect(throws: InMyLifeError.toolError("\"foo\" is not in the word lists.")) {
            _ = try InMyLifeMCPClient.extractToolText(from: Data(errResp.utf8), contentType: "application/json")
        }
    }

    @Test("CartoonIllustration returns URL only for existing cartoon SVGs and blocks traversal")
    func cartoonLookup() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("whereispp-cartoons-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let svgURL = dir.appendingPathComponent("abandon.svg")
        try Data("<svg/>".utf8).write(to: svgURL)

        #expect(CartoonIllustration.url(for: "Abandon", directory: dir)?.lastPathComponent == "abandon.svg")
        #expect(CartoonIllustration.url(for: "  abandon ", directory: dir)?.lastPathComponent == "abandon.svg")
        #expect(CartoonIllustration.url(for: "nonexistent", directory: dir) == nil)
        #expect(CartoonIllustration.url(for: "../abandon", directory: dir) == nil)
        #expect(CartoonIllustration.url(for: "a/b", directory: dir) == nil)
    }
}
