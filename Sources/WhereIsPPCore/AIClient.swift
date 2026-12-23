import Foundation

public enum AIProvider: String, CaseIterable, Identifiable, Codable, Sendable {
    case gemini
    case openai
    case claude

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .gemini: return "Gemini"
        case .openai: return "OpenAI"
        case .claude: return "Claude"
        }
    }

    public var defaultModel: String {
        switch self {
        case .gemini: return "gemini-2.5-flash"
        case .openai: return "gpt-4o-mini"
        case .claude: return "claude-sonnet-4-5"
        }
    }

    public var apiKeyPlaceholder: String {
        switch self {
        case .gemini: return "AIza..."
        case .openai: return "sk-..."
        case .claude: return "sk-ant-..."
        }
    }
}

public struct AIMessage: Identifiable, Hashable, Codable, Sendable {
    public enum Role: String, Codable, Sendable {
        case user
        case assistant
    }

    public let id: UUID
    public let role: Role
    public var content: String

    public init(id: UUID = UUID(), role: Role, content: String) {
        self.id = id
        self.role = role
        self.content = content
    }
}

public enum AIClientError: LocalizedError, Sendable, Equatable {
    case missingAPIKey(AIProvider)
    case invalidURL
    case httpError(statusCode: Int, message: String)
    case emptyResponse

    public var errorDescription: String? {
        switch self {
        case .missingAPIKey(let provider):
            return "No \(provider.displayName) API key set. Open AI Settings (/settings) to add one."
        case .invalidURL:
            return "Invalid API endpoint URL."
        case .httpError(let statusCode, let message):
            return "API error (\(statusCode)): \(message)"
        case .emptyResponse:
            return "The model returned an empty response."
        }
    }
}

public struct AIClient: Sendable {
    public static let defaultSystemPrompt =
        "You are a fast, helpful assistant inside a macOS launcher called WhereIsPP. Keep answers concise, clear, and directly useful unless the user asks for detail."

    public init() {}

    public static func buildRequest(
        provider: AIProvider,
        model: String,
        apiKey: String,
        messages: [AIMessage],
        systemPrompt: String = AIClient.defaultSystemPrompt
    ) throws -> URLRequest {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else {
            throw AIClientError.missingAPIKey(provider)
        }

        let effectiveModel = model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? provider.defaultModel
            : model.trimmingCharacters(in: .whitespacesAndNewlines)

        switch provider {
        case .gemini:
            let encodedModel = effectiveModel.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? effectiveModel
            guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(encodedModel):streamGenerateContent?alt=sse") else {
                throw AIClientError.invalidURL
            }
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(trimmedKey, forHTTPHeaderField: "x-goog-api-key")

            let contents: [[String: Any]] = messages.map { msg in
                [
                    "role": msg.role == .user ? "user" : "model",
                    "parts": [["text": msg.content]]
                ]
            }
            let body: [String: Any] = [
                "systemInstruction": ["parts": [["text": systemPrompt]]],
                "contents": contents
            ]
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            return request

        case .openai:
            guard let url = URL(string: "https://api.openai.com/v1/chat/completions") else {
                throw AIClientError.invalidURL
            }
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("Bearer \(trimmedKey)", forHTTPHeaderField: "Authorization")

            var apiMessages: [[String: String]] = [
                ["role": "system", "content": systemPrompt]
            ]
            for msg in messages {
                apiMessages.append([
                    "role": msg.role == .user ? "user" : "assistant",
                    "content": msg.content
                ])
            }

            let body: [String: Any] = [
                "model": effectiveModel,
                "stream": true,
                "messages": apiMessages
            ]
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            return request

        case .claude:
            guard let url = URL(string: "https://api.anthropic.com/v1/messages") else {
                throw AIClientError.invalidURL
            }
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(trimmedKey, forHTTPHeaderField: "x-api-key")
            request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")

            let apiMessages: [[String: String]] = messages.map { msg in
                [
                    "role": msg.role == .user ? "user" : "assistant",
                    "content": msg.content
                ]
            }
            let body: [String: Any] = [
                "model": effectiveModel,
                "max_tokens": 1024,
                "stream": true,
                "system": systemPrompt,
                "messages": apiMessages
            ]
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            return request
        }
    }

    /// Parses a single SSE `data:` JSON payload into the text delta for the given provider.
    public static func parseSSEPayload(_ payload: String, provider: AIProvider) -> String? {
        let trimmed = payload.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != "[DONE]",
              let data = trimmed.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        switch provider {
        case .gemini:
            guard let candidates = json["candidates"] as? [[String: Any]],
                  let first = candidates.first,
                  let content = first["content"] as? [String: Any],
                  let parts = content["parts"] as? [[String: Any]] else {
                return nil
            }
            let combined = parts.compactMap { $0["text"] as? String }.joined()
            return combined.isEmpty ? nil : combined

        case .openai:
            guard let choices = json["choices"] as? [[String: Any]],
                  let first = choices.first,
                  let delta = first["delta"] as? [String: Any],
                  let text = delta["content"] as? String,
                  !text.isEmpty else {
                return nil
            }
            return text

        case .claude:
            guard let type = json["type"] as? String,
                  type == "content_block_delta",
                  let delta = json["delta"] as? [String: Any],
                  let text = delta["text"] as? String,
                  !text.isEmpty else {
                return nil
            }
            return text
        }
    }

    public static func extractErrorMessage(from body: String) -> String {
        if let data = body.data(using: .utf8),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let errorObj = json["error"] as? [String: Any],
               let msg = errorObj["message"] as? String,
               !msg.isEmpty {
                return msg
            }
            if let msg = json["message"] as? String, !msg.isEmpty {
                return msg
            }
        }
        let cleaned = body.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "Unexpected server response" : String(cleaned.prefix(240))
    }

    public func streamResponse(
        provider: AIProvider,
        model: String,
        apiKey: String,
        messages: [AIMessage]
    ) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let request = try Self.buildRequest(
                        provider: provider,
                        model: model,
                        apiKey: apiKey,
                        messages: messages
                    )

                    let (bytes, response) = try await URLSession.shared.bytes(for: request)
                    guard let httpResponse = response as? HTTPURLResponse else {
                        throw AIClientError.emptyResponse
                    }

                    if !(200...299).contains(httpResponse.statusCode) {
                        var errorBody = ""
                        for try await line in bytes.lines {
                            errorBody += line + "\n"
                            if errorBody.count > 2048 { break }
                        }
                        throw AIClientError.httpError(
                            statusCode: httpResponse.statusCode,
                            message: Self.extractErrorMessage(from: errorBody)
                        )
                    }

                    var yieldedAny = false
                    for try await line in bytes.lines {
                        if Task.isCancelled { break }
                        guard line.hasPrefix("data:") else { continue }
                        let payload = String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                        if payload == "[DONE]" { break }
                        if let delta = Self.parseSSEPayload(payload, provider: provider) {
                            yieldedAny = true
                            continuation.yield(delta)
                        }
                    }

                    if !yieldedAny && !Task.isCancelled {
                        throw AIClientError.emptyResponse
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }
}
