import Foundation
import OSLog

/// Anthropic Claude Messages API provider with SSE streaming support.
/// Swap for OpenAIProvider or LocalProvider by changing AppContainer binding.
actor ClaudeProvider: AIProviding {
    private let apiKey: String
    private let model: String
    private let maxTokens: Int
    private let baseURL = URL(string: "https://api.anthropic.com/v1/messages")!
    private let logger = Logger(subsystem: "com.ajaygirolkar.fintechvault", category: "ClaudeProvider")

    init(
        apiKey: String,
        model: String = "claude-haiku-4-5-20251001",
        maxTokens: Int = 1024
    ) {
        self.apiKey = apiKey
        self.model = model
        self.maxTokens = maxTokens
    }

    // MARK: - AIProviding

    func send(messages: [AIMessage], systemPrompt: String) async throws -> String {
        var result = ""
        for try await chunk in await stream(messages: messages, systemPrompt: systemPrompt) {
            result += chunk
        }
        return result
    }

    func stream(messages: [AIMessage], systemPrompt: String) async -> AsyncThrowingStream<String, Error> {
        let request: URLRequest
        do {
            request = try buildRequest(messages: messages, systemPrompt: systemPrompt)
        } catch {
            return AsyncThrowingStream { $0.finish(throwing: error) }
        }

        let logger = self.logger

        return AsyncThrowingStream { continuation in
            Task {
                do {
                    let (bytes, response) = try await URLSession.shared.bytes(for: request)

                    guard let http = response as? HTTPURLResponse else {
                        throw AIError.streamInterrupted
                    }

                    if http.statusCode == 401 { throw AIError.invalidAPIKey }
                    if http.statusCode == 429 { throw AIError.rateLimited }
                    if !(200..<300).contains(http.statusCode) {
                        var body = Data()
                        for try await byte in bytes { body.append(byte) }
                        let text = String(data: body, encoding: .utf8) ?? ""
                        logger.error("ClaudeProvider HTTP \(http.statusCode) body: \(text, privacy: .public)")
                        throw AIError.providerError(statusCode: http.statusCode, message: text.isEmpty ? "HTTP \(http.statusCode)" : text)
                    }

                    for try await line in bytes.lines {
                        guard line.hasPrefix("data: ") else { continue }
                        let jsonStr = String(line.dropFirst(6))
                        guard jsonStr != "[DONE]" else { break }

                        if let text = Self.extractTextDelta(from: jsonStr) {
                            continuation.yield(text)
                        } else if Self.isErrorEvent(jsonStr) {
                            let msg = Self.extractErrorMessage(from: jsonStr) ?? "Provider error"
                            throw AIError.providerError(statusCode: http.statusCode, message: msg)
                        }
                    }

                    continuation.finish()
                } catch let error as AIError {
                    logger.error("ClaudeProvider stream error: \(error.technicalReason)")
                    continuation.finish(throwing: error)
                } catch let urlError as URLError where urlError.code == .notConnectedToInternet {
                    continuation.finish(throwing: AIError.networkOffline)
                } catch {
                    continuation.finish(throwing: AIError.streamInterrupted)
                }
            }
        }
    }

    func reset() async {
        // No persistent session state to clear for REST provider
    }

    // MARK: - Private

    private func buildRequest(messages: [AIMessage], systemPrompt: String) throws -> URLRequest {
        let cleaned = messages
            .map { AIMessage(id: $0.id, role: $0.role, content: $0.content.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .filter { !$0.content.isEmpty }
        guard !cleaned.isEmpty else {
            throw AIError.providerError(statusCode: 400, message: "messages array is empty")
        }

        var req = URLRequest(url: baseURL)
        req.httpMethod = "POST"
        req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.setValue("text/event-stream", forHTTPHeaderField: "accept")
        req.timeoutInterval = 60

        let trimmedSystem = systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = ClaudeRequest(
            model: model,
            maxTokens: maxTokens,
            system: trimmedSystem.isEmpty ? nil : trimmedSystem,
            messages: cleaned.map { ClaudeMessage(role: $0.role.rawValue, content: $0.content) },
            stream: true
        )
        req.httpBody = try JSONEncoder().encode(body)
        return req
    }

    private static func extractTextDelta(from jsonString: String) -> String? {
        guard let data = jsonString.data(using: .utf8),
              let event = try? JSONDecoder().decode(SSEEvent.self, from: data),
              event.type == "content_block_delta",
              event.delta?.type == "text_delta",
              let text = event.delta?.text
        else { return nil }
        return text
    }

    private static func isErrorEvent(_ jsonString: String) -> Bool {
        jsonString.contains("\"error\"") && jsonString.contains("\"type\"")
    }

    private static func extractErrorMessage(from jsonString: String) -> String? {
        guard let data = jsonString.data(using: .utf8),
              let event = try? JSONDecoder().decode(SSEErrorEvent.self, from: data),
              event.type == "error"
        else { return nil }
        return event.error?.message
    }
}

// MARK: - Request / Response Models

private struct ClaudeRequest: Encodable {
    let model: String
    let maxTokens: Int
    let system: String?
    let messages: [ClaudeMessage]
    let stream: Bool

    enum CodingKeys: String, CodingKey {
        case model
        case maxTokens = "max_tokens"
        case system
        case messages
        case stream
    }
}

private struct ClaudeMessage: Encodable {
    let role: String
    let content: String
}

private struct SSEEvent: Decodable {
    let type: String
    let delta: SSEDelta?
}

private struct SSEDelta: Decodable {
    let type: String?
    let text: String?
}

private struct SSEErrorEvent: Decodable {
    let type: String
    let error: SSEError?
}

private struct SSEError: Decodable {
    let type: String?
    let message: String?
}
