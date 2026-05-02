import Foundation
import OSLog

/// Perplexity Sonar API — OpenAI-compatible endpoint with SSE streaming.
actor PerplexityProvider: AIProviding {
    private let apiKey: String
    private let model: String
    private let maxTokens: Int
    private let baseURL = URL(string: "https://api.perplexity.ai/chat/completions")!
    private let logger = Logger(subsystem: "com.ajaygirolkar.fintechvault", category: "PerplexityProvider")

    init(apiKey: String, model: String = "sonar", maxTokens: Int = 1024) {
        self.apiKey = apiKey
        self.model = model
        self.maxTokens = maxTokens
    }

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
                        logger.error("PerplexityProvider HTTP \(http.statusCode) body: \(text, privacy: .public)")
                        throw AIError.providerError(statusCode: http.statusCode, message: text.isEmpty ? "HTTP \(http.statusCode)" : text)
                    }

                    for try await line in bytes.lines {
                        guard line.hasPrefix("data: ") else { continue }
                        let jsonStr = String(line.dropFirst(6))
                        guard jsonStr != "[DONE]" else { break }

                        if let text = Self.extractContent(from: jsonStr) {
                            continuation.yield(text)
                        }
                    }

                    continuation.finish()
                } catch let error as AIError {
                    logger.error("PerplexityProvider stream error: \(error.technicalReason)")
                    continuation.finish(throwing: error)
                } catch let urlError as URLError where urlError.code == .notConnectedToInternet {
                    continuation.finish(throwing: AIError.networkOffline)
                } catch {
                    continuation.finish(throwing: AIError.streamInterrupted)
                }
            }
        }
    }

    func reset() async {}

    // MARK: - Private

    private func buildRequest(messages: [AIMessage], systemPrompt: String) throws -> URLRequest {
        let cleaned = messages
            .map { AIMessage(id: $0.id, role: $0.role, content: $0.content.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .filter { !$0.content.isEmpty }

        var payload: [PerplexityMessage] = []
        let trimmedSystem = systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedSystem.isEmpty {
            payload.append(PerplexityMessage(role: "system", content: trimmedSystem))
        }
        payload += cleaned.map { PerplexityMessage(role: $0.role.rawValue, content: $0.content) }

        guard !payload.isEmpty else {
            throw AIError.providerError(statusCode: 400, message: "messages array is empty")
        }

        var req = URLRequest(url: baseURL)
        req.httpMethod = "POST"
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 60

        let body = PerplexityRequest(model: model, messages: payload, maxTokens: maxTokens, stream: true)
        req.httpBody = try JSONEncoder().encode(body)
        return req
    }

    private static func extractContent(from jsonString: String) -> String? {
        guard let data = jsonString.data(using: .utf8),
              let chunk = try? JSONDecoder().decode(PerplexityChunk.self, from: data),
              let content = chunk.choices.first?.delta.content
        else { return nil }
        return content
    }
}

// MARK: - Models

private struct PerplexityRequest: Encodable {
    let model: String
    let messages: [PerplexityMessage]
    let maxTokens: Int
    let stream: Bool

    enum CodingKeys: String, CodingKey {
        case model, messages, stream
        case maxTokens = "max_tokens"
    }
}

private struct PerplexityMessage: Encodable {
    let role: String
    let content: String
}

private struct PerplexityChunk: Decodable {
    let choices: [PerplexityChoice]
}

private struct PerplexityChoice: Decodable {
    let delta: PerplexityDelta
}

private struct PerplexityDelta: Decodable {
    let content: String?
}
