import CryptoKit
import Foundation

// MARK: - Vocabulary Models (mirrors in-my-life src/mcp/tools/vocabulary.ts)

public enum VocabStatus: String, CaseIterable, Codable, Hashable, Sendable {
    case learning
    case later
    case known
    case unmarked

    public var displayName: String {
        switch self {
        case .learning: return "Learning"
        case .later: return "Later"
        case .known: return "Known"
        case .unmarked: return "Unmarked"
        }
    }
}

public struct VocabWord: Identifiable, Hashable, Codable, Sendable {
    public var id: String { word.lowercased() }
    public let word: String
    public let meaning: String
    public let thai: String?
    public let rank: Int?
    public let status: VocabStatus
    public let note: String?
    public let percentToKnown: Int
    public let nextReview: String?

    enum CodingKeys: String, CodingKey {
        case word
        case meaning
        case thai
        case rank
        case status
        case note
        case percentToKnown = "percent_to_known"
        case nextReview = "next_review"
    }

    public init(
        word: String,
        meaning: String,
        thai: String? = nil,
        rank: Int? = nil,
        status: VocabStatus = .unmarked,
        note: String? = nil,
        percentToKnown: Int = 0,
        nextReview: String? = nil
    ) {
        self.word = word
        self.meaning = meaning
        self.thai = thai
        self.rank = rank
        self.status = status
        self.note = note
        self.percentToKnown = percentToKnown
        self.nextReview = nextReview
    }
}

public struct FindWordsResponse: Hashable, Codable, Sendable {
    public let total: Int
    public let words: [VocabWord]

    public init(total: Int, words: [VocabWord]) {
        self.total = total
        self.words = words
    }
}

public struct VocabReviewStatus: Hashable, Codable, Sendable {
    public let learning: Int
    public let later: Int
    public let known: Int
    public let dueNow: Int
    public let dueWords: [String]
    public let nextReview: String?

    enum CodingKeys: String, CodingKey {
        case learning
        case later
        case known
        case dueNow = "due_now"
        case dueWords = "due_words"
        case nextReview = "next_review"
    }

    public init(
        learning: Int,
        later: Int,
        known: Int,
        dueNow: Int,
        dueWords: [String],
        nextReview: String? = nil
    ) {
        self.learning = learning
        self.later = later
        self.known = known
        self.dueNow = dueNow
        self.dueWords = dueWords
        self.nextReview = nextReview
    }
}

public struct MarkWordsResponse: Hashable, Codable, Sendable {
    public let status: VocabStatus
    public let saved: [String]

    public init(status: VocabStatus, saved: [String]) {
        self.status = status
        self.saved = saved
    }
}

// MARK: - Learn Input Parsing

public struct LearnWordInput: Equatable, Sendable {
    public let word: String
    public let meaning: String?

    public init(word: String, meaning: String? = nil) {
        self.word = word
        self.meaning = meaning
    }

    /// Parses `"ephemeral"` or `"ephemeral - lasting a short time"` or `"ephemeral: lasting a short time"`.
    public static func parse(_ raw: String) -> LearnWordInput? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        for separator in [" - ", " — ", ": "] {
            if let range = trimmed.range(of: separator) {
                let word = trimmed[..<range.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
                let meaning = trimmed[range.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
                guard !word.isEmpty else { return nil }
                return LearnWordInput(word: word, meaning: meaning.isEmpty ? nil : meaning)
            }
        }

        return LearnWordInput(word: trimmed, meaning: nil)
    }
}

// MARK: - OAuth & MCP Errors

public enum InMyLifeError: LocalizedError, Sendable, Equatable {
    case notConfigured
    case notConnected
    case invalidURL
    case unauthorized
    case toolError(String)
    case httpError(statusCode: Int, message: String)
    case protocolError(String)

    public var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Set your In My Life URL in Settings (/settings) first."
        case .notConnected:
            return "In My Life is not connected. Open Settings (/settings) to sign in."
        case .invalidURL:
            return "Invalid In My Life URL."
        case .unauthorized:
            return "In My Life session expired or was disconnected. Sign in again in Settings."
        case .toolError(let message):
            return message
        case .httpError(let statusCode, let message):
            return "In My Life error (\(statusCode)): \(message)"
        case .protocolError(let message):
            return "MCP response error: \(message)"
        }
    }
}

// MARK: - URL Normalization & PKCE Helpers

public enum InMyLifeURLHelper: Sendable {
    /// Normalizes a user-entered URL (with or without scheme or trailing `/mcp`) into the `/mcp` endpoint URL.
    public static func mcpEndpoint(from rawInput: String) -> URL? {
        var trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if !trimmed.contains("://") {
            trimmed = "https://" + trimmed
        }
        guard var components = URLComponents(string: trimmed),
              let scheme = components.scheme?.lowercased(),
              (scheme == "https" || scheme == "http"),
              let host = components.host, !host.isEmpty else {
            return nil
        }

        var path = components.path
        while path.hasSuffix("/") && path.count > 1 {
            path.removeLast()
        }
        if path.isEmpty || path == "/" {
            components.path = "/mcp"
        } else if path != "/mcp" && !path.hasSuffix("/mcp") {
            components.path = path + "/mcp"
        } else {
            components.path = path
        }
        components.query = nil
        components.fragment = nil
        return components.url
    }

    /// Returns the RFC 9728 protected resource metadata URL for the `/mcp` endpoint.
    public static func resourceMetadataURL(for mcpEndpoint: URL) -> URL? {
        guard var components = URLComponents(url: mcpEndpoint, resolvingAgainstBaseURL: false) else {
            return nil
        }
        let path = components.path
        components.path = "/.well-known/oauth-protected-resource" + (path.hasPrefix("/") ? path : "/\(path)")
        components.query = nil
        components.fragment = nil
        return components.url
    }
}

public struct PKCEPair: Sendable, Equatable {
    public let verifier: String
    public let challenge: String

    public init(verifier: String, challenge: String) {
        self.verifier = verifier
        self.challenge = challenge
    }

    public static func generate() -> PKCEPair {
        var bytes = [UInt8](repeating: 0, count: 32)
        for i in bytes.indices {
            bytes[i] = UInt8.random(in: 0...255)
        }
        let verifier = base64URLEncode(Data(bytes))
        return from(verifier: verifier)
    }

    public static func from(verifier: String) -> PKCEPair {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        let challenge = base64URLEncode(Data(digest))
        return PKCEPair(verifier: verifier, challenge: challenge)
    }

    public static func base64URLEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

// MARK: - MCP Streamable HTTP Client

public struct InMyLifeMCPClient: Sendable {
    public init() {}

    public static func buildToolCallRequest(
        endpoint: URL,
        accessToken: String,
        toolName: String,
        arguments: [String: Any],
        requestID: Int = 1
    ) throws -> URLRequest {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json, text/event-stream", forHTTPHeaderField: "Accept")
        request.setValue("2025-03-26", forHTTPHeaderField: "MCP-Protocol-Version")

        let payload: [String: Any] = [
            "jsonrpc": "2.0",
            "id": requestID,
            "method": "tools/call",
            "params": [
                "name": toolName,
                "arguments": arguments
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        return request
    }

    /// Parses either direct JSON or `text/event-stream` (`data:` frames) from an MCP `tools/call` response
    /// and returns the tool's text payload (or throws `InMyLifeError.toolError`).
    public static func extractToolText(from data: Data, contentType: String?) throws -> String {
        let jsonData: Data
        if let contentType, contentType.lowercased().contains("text/event-stream") {
            jsonData = try extractLastSSEJSON(from: data)
        } else if let text = String(data: data, encoding: .utf8),
                  text.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("event:")
                    || text.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("data:") {
            jsonData = try extractLastSSEJSON(from: data)
        } else {
            jsonData = data
        }

        guard let obj = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
            throw InMyLifeError.protocolError("Could not decode JSON-RPC response.")
        }

        if let rpcError = obj["error"] as? [String: Any] {
            let message = (rpcError["message"] as? String) ?? "Unknown MCP error"
            throw InMyLifeError.toolError(message)
        }

        guard let result = obj["result"] as? [String: Any] else {
            throw InMyLifeError.protocolError("Missing result field in MCP response.")
        }

        let content = result["content"] as? [[String: Any]] ?? []
        let text = content.compactMap { $0["text"] as? String }.joined(separator: "\n")

        if (result["isError"] as? Bool) == true {
            throw InMyLifeError.toolError(text.isEmpty ? "Tool call failed." : text)
        }

        guard !text.isEmpty else {
            throw InMyLifeError.protocolError("Empty tool response.")
        }
        return text
    }

    private static func extractLastSSEJSON(from data: Data) throws -> Data {
        guard let raw = String(data: data, encoding: .utf8) else {
            throw InMyLifeError.protocolError("Invalid UTF-8 in SSE stream.")
        }

        var candidatePayloads: [String] = []
        for line in raw.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("data:") else { continue }
            let payload = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces)
            if !payload.isEmpty && payload != "[DONE]" {
                candidatePayloads.append(payload)
            }
        }

        // Prefer the last JSON-RPC object containing a `result` or `error`
        for payload in candidatePayloads.reversed() {
            if let d = payload.data(using: .utf8),
               let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
               obj["result"] != nil || obj["error"] != nil {
                return d
            }
        }

        if let last = candidatePayloads.last, let d = last.data(using: .utf8) {
            return d
        }
        throw InMyLifeError.protocolError("No JSON payload found in SSE response.")
    }

    public func callTool<T: Decodable>(
        endpoint: URL,
        accessToken: String,
        toolName: String,
        arguments: [String: Any],
        as type: T.Type
    ) async throws -> T {
        let request = try Self.buildToolCallRequest(
            endpoint: endpoint,
            accessToken: accessToken,
            toolName: toolName,
            arguments: arguments
        )

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw InMyLifeError.protocolError("Non-HTTP response from server.")
        }

        if http.statusCode == 401 {
            throw InMyLifeError.unauthorized
        }
        guard (200...299).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw InMyLifeError.httpError(
                statusCode: http.statusCode,
                message: body.isEmpty ? "Request failed" : String(body.prefix(200))
            )
        }

        let toolText = try Self.extractToolText(
            from: data,
            contentType: http.value(forHTTPHeaderField: "Content-Type")
        )
        guard let payloadData = toolText.data(using: .utf8) else {
            throw InMyLifeError.protocolError("Invalid tool text encoding.")
        }
        return try JSONDecoder().decode(T.self, from: payloadData)
    }

    public func findWords(
        endpoint: URL,
        accessToken: String,
        search: String,
        limit: Int = 12
    ) async throws -> FindWordsResponse {
        try await callTool(
            endpoint: endpoint,
            accessToken: accessToken,
            toolName: "find_words",
            arguments: ["search": search, "limit": limit],
            as: FindWordsResponse.self
        )
    }

    public func reviewStatus(
        endpoint: URL,
        accessToken: String
    ) async throws -> VocabReviewStatus {
        try await callTool(
            endpoint: endpoint,
            accessToken: accessToken,
            toolName: "review_status",
            arguments: [:],
            as: VocabReviewStatus.self
        )
    }

    public func markWord(
        endpoint: URL,
        accessToken: String,
        word: String,
        status: VocabStatus,
        meaning: String? = nil
    ) async throws -> MarkWordsResponse {
        var entry: [String: Any] = ["word": word]
        if let meaning, !meaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            entry["meaning"] = meaning.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return try await callTool(
            endpoint: endpoint,
            accessToken: accessToken,
            toolName: "mark_words",
            arguments: [
                "status": status.rawValue,
                "words": [entry]
            ],
            as: MarkWordsResponse.self
        )
    }
}
