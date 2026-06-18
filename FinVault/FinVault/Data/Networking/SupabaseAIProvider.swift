import Foundation
import OSLog

/// `AIProviding` backed by the Supabase `ai-analyze` Edge Function.
///
/// Keeps the model API key **server-side** — the device only sends its Supabase JWT plus the chat
/// payload, so no third-party AI key ships in the app. Drop-in replacement for the on-device
/// providers (`PerplexityProvider` etc.); `AppContainer` wires it whenever Supabase keys are present.
///
/// Lives in the app target (not iOSKit/AIKit) because iOSKit is a pinned remote SPM package — this is
/// app-specific backend glue, so it sits next to `SupabaseREST`. `AIProviding`/`AIMessage`/`AIError`
/// are public AIKit types, visible via the app's `@_exported import AIKit`.
///
/// The Edge Function returns a single JSON body today, so `stream` yields the whole response once.
/// When the function gains SSE, swap `stream` to consume `URLSession.bytes(for:)`.
actor SupabaseAIProvider: AIProviding {
    private let endpoint: URL
    private let anonKey: String
    private let accessTokenProvider: (@Sendable () async throws -> String?)?
    private let maxTokens: Int
    private let session: URLSession
    private let logger = Logger(subsystem: "com.ajaygirolkar.fintechvault", category: "ai")

    init(
        supabaseURL: URL,
        anonKey: String,
        accessTokenProvider: (@Sendable () async throws -> String?)? = nil,
        maxTokens: Int = 1024,
        session: URLSession = .shared
    ) {
        self.endpoint = supabaseURL
            .appendingPathComponent("functions/v1")
            .appendingPathComponent("ai-analyze")
        self.anonKey = anonKey
        self.accessTokenProvider = accessTokenProvider
        self.maxTokens = maxTokens
        self.session = session
    }

    func send(messages: [AIMessage], systemPrompt: String) async throws -> String {
        let cleaned = messages
            .map { ($0.role, $0.content.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .filter { !$0.1.isEmpty }
            .map { ChatMessage(role: $0.0.rawValue, content: $0.1) }
        guard !cleaned.isEmpty else {
            throw AIError.providerError(statusCode: 400, message: "messages array is empty")
        }

        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue(anonKey, forHTTPHeaderField: "apikey")
        req.timeoutInterval = 60
        if let provider = accessTokenProvider,
           let token = try? await provider(),
           !token.isEmpty {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        } else {
            req.setValue("Bearer \(anonKey)", forHTTPHeaderField: "Authorization")
        }

        let trimmedSystem = systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = AnalyzeRequest(
            messages: cleaned,
            systemPrompt: trimmedSystem.isEmpty ? nil : trimmedSystem,
            maxTokens: maxTokens
        )
        req.httpBody = try JSONEncoder().encode(body)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch let urlError as URLError where urlError.code == .notConnectedToInternet {
            throw AIError.networkOffline
        } catch {
            throw AIError.streamInterrupted
        }

        guard let http = response as? HTTPURLResponse else { throw AIError.streamInterrupted }
        if http.statusCode == 401 { throw AIError.invalidAPIKey }
        if http.statusCode == 429 { throw AIError.rateLimited }
        guard (200..<300).contains(http.statusCode) else {
            let text = String(data: data, encoding: .utf8) ?? "HTTP \(http.statusCode)"
            logger.error("SupabaseAIProvider HTTP \(http.statusCode) body: \(text, privacy: .public)")
            throw AIError.providerError(statusCode: http.statusCode, message: text)
        }

        guard let decoded = try? JSONDecoder().decode(AnalyzeResponse.self, from: data) else {
            throw AIError.streamInterrupted
        }
        return decoded.text
    }

    func stream(messages: [AIMessage], systemPrompt: String) async -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            Task {
                do {
                    let text = try await send(messages: messages, systemPrompt: systemPrompt)
                    continuation.yield(text)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    func reset() async {}

    private struct ChatMessage: Encodable {
        let role: String
        let content: String
    }

    private struct AnalyzeRequest: Encodable {
        let messages: [ChatMessage]
        let systemPrompt: String?
        let maxTokens: Int

        enum CodingKeys: String, CodingKey {
            case messages
            case systemPrompt = "system_prompt"
            case maxTokens = "max_tokens"
        }
    }

    private struct AnalyzeResponse: Decodable {
        let text: String
    }
}
