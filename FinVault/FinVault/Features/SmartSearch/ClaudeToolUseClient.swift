import Foundation
import OSLog

// MARK: - Public protocol (stubbable for tests)

/// One natural-language turn: the client may call back to run a tool, then streams a
/// final answer. The reusable `ClaudeProvider` in AIKit is text-only and its request
/// types are `private`, so this is a NEW, self-contained tool-use path that does NOT
/// touch the streaming provider. API-key handling mirrors FinAI (APIKeys.claudeAPI).
protocol SmartSearchAIClienting: Sendable {
    /// - Parameters:
    ///   - query: the user's natural-language question.
    ///   - runTool: invoked when Claude requests the tool; given the decoded args it must
    ///     return the JSON `tool_result` string. Runs the repo query in the caller.
    ///   - onText: streamed deltas of the final natural-language answer.
    /// - Returns: the structured query Claude chose (nil if it answered without the tool).
    func answer(
        query: String,
        runTool: @Sendable (TransactionQuery) async throws -> String,
        onText: @Sendable @escaping (String) -> Void
    ) async throws -> TransactionQuery?
}

// MARK: - Anthropic tool-use client (non-streaming round-trip + streamed final turn)

actor ClaudeToolUseClient: SmartSearchAIClienting {
    private let apiKey: String
    private let model: String
    private let maxTokens: Int
    private let systemPrompt: String
    private let session: URLSession
    private let baseURL = URL(string: "https://api.anthropic.com/v1/messages")!
    private let logger = Logger(subsystem: "com.ajaygirolkar.fintechvault", category: "SmartSearch")

    init(
        apiKey: String,
        model: String = "claude-haiku-4-5-20251001",
        maxTokens: Int = 1024,
        systemPrompt: String = SmartSearchAIClientDefaults.systemPrompt,
        session: URLSession = .shared
    ) {
        self.apiKey = apiKey
        self.model = model
        self.maxTokens = maxTokens
        self.systemPrompt = systemPrompt
        self.session = session
    }

    func answer(
        query: String,
        runTool: @Sendable (TransactionQuery) async throws -> String,
        onText: @Sendable @escaping (String) -> Void
    ) async throws -> TransactionQuery? {
        guard !apiKey.isEmpty, !apiKey.contains("REPLACE_ME") else {
            throw AIError.invalidAPIKey
        }

        var messages: [WireMessage] = [.init(role: "user", content: [.text(query)])]
        var chosenQuery: TransactionQuery?

        // Turn 1: let Claude decide whether to call the tool (non-streaming).
        let first = try await send(messages: messages, stream: false)

        // If Claude went straight to text, surface it and finish.
        let toolUses = first.content.filter { $0.type == "tool_use" }
        guard !toolUses.isEmpty else {
            for block in first.content where block.type == "text" {
                onText(block.text ?? "")
            }
            return nil
        }

        // Record the assistant's tool_use turn verbatim so the result lines up.
        messages.append(.init(role: "assistant", content: first.content.map(WireContent.from)))

        // Execute each requested tool call and stage the tool_result blocks.
        var resultBlocks: [WireContent] = []
        for use in toolUses {
            let decoded = SmartSearchTool.decodeQuery(from: use.input ?? [:])
            if chosenQuery == nil { chosenQuery = decoded }
            let resultJSON = (try? await runTool(decoded)) ?? #"{"count":0,"transactions":[]}"#
            resultBlocks.append(.toolResult(toolUseID: use.id ?? "", content: resultJSON))
        }
        messages.append(.init(role: "user", content: resultBlocks))

        // Turn 2: Claude writes the final natural-language answer (streamed).
        try await streamFinalAnswer(messages: messages, onText: onText)
        return chosenQuery
    }

    // MARK: - Networking

    private func buildRequest(messages: [WireMessage], stream: Bool) throws -> URLRequest {
        var req = URLRequest(url: baseURL)
        req.httpMethod = "POST"
        req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.timeoutInterval = 60
        if stream { req.setValue("text/event-stream", forHTTPHeaderField: "accept") }

        let body = WireRequest(
            model: model,
            maxTokens: maxTokens,
            system: systemPrompt,
            messages: messages,
            tools: [SmartSearchTool.definition],
            stream: stream
        )
        req.httpBody = try JSONEncoder().encode(body)
        return req
    }

    /// Non-streaming POST → decoded assistant message (used for the tool-decision turn).
    private func send(messages: [WireMessage], stream: Bool) async throws -> WireResponse {
        let request = try buildRequest(messages: messages, stream: stream)
        let (data, response) = try await session.data(for: request)
        try Self.validate(response, body: data, logger: logger)
        do {
            return try JSONDecoder().decode(WireResponse.self, from: data)
        } catch {
            logger.error("SmartSearch decode failed: \(error.localizedDescription, privacy: .public)")
            throw AIError.streamInterrupted
        }
    }

    /// Streams the second turn, yielding text deltas to `onText`.
    private func streamFinalAnswer(
        messages: [WireMessage],
        onText: @Sendable @escaping (String) -> Void
    ) async throws {
        let request = try buildRequest(messages: messages, stream: true)
        let (bytes, response) = try await session.bytes(for: request)
        try Self.validate(response, body: Data(), logger: logger)

        for try await line in bytes.lines {
            guard line.hasPrefix("data: ") else { continue }
            let json = String(line.dropFirst(6))
            guard json != "[DONE]" else { break }
            if let text = Self.extractTextDelta(from: json) {
                onText(text)
            }
        }
    }

    private static func validate(_ response: URLResponse, body: Data, logger: Logger) throws {
        guard let http = response as? HTTPURLResponse else { throw AIError.streamInterrupted }
        if http.statusCode == 401 { throw AIError.invalidAPIKey }
        if http.statusCode == 429 { throw AIError.rateLimited }
        if !(200..<300).contains(http.statusCode) {
            let text = String(data: body, encoding: .utf8) ?? ""
            logger.error("SmartSearch HTTP \(http.statusCode): \(text, privacy: .public)")
            throw AIError.providerError(statusCode: http.statusCode, message: text.isEmpty ? "HTTP \(http.statusCode)" : text)
        }
    }

    private static func extractTextDelta(from json: String) -> String? {
        guard let data = json.data(using: .utf8),
              let event = try? JSONDecoder().decode(StreamEvent.self, from: data),
              event.type == "content_block_delta",
              event.delta?.type == "text_delta"
        else { return nil }
        return event.delta?.text
    }
}

enum SmartSearchAIClientDefaults {
    static let systemPrompt = """
    You are FinVault's transaction search assistant for an Indian fintech app (currency ₹).
    The user asks in natural language. Use the queryTransactions tool to fetch the relevant
    transactions, then answer concisely: state the count, the total spend/credit when relevant,
    and call out the largest items. Use Indian Rupee formatting. Do not invent transactions that
    are not in the tool result. If the result is empty, say so plainly.
    """
}

// MARK: - Streaming SSE shape

private struct StreamEvent: Decodable {
    let type: String
    let delta: StreamDelta?
}

private struct StreamDelta: Decodable {
    let type: String?
    let text: String?
}
