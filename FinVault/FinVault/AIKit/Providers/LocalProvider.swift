import Foundation

/// On-device AI provider placeholder for Phase 4.
/// Will use MLX Swift or CoreML with a quantized model (phi-3-mini, llama).
/// No API key required — fully private, works offline.
actor LocalProvider: AIProviding {
    init() {}

    func send(messages: [AIMessage], systemPrompt: String) async throws -> String {
        throw AIError.providerError(statusCode: 0, message: "LocalProvider not implemented. Coming in Phase 4.")
    }

    func stream(messages: [AIMessage], systemPrompt: String) async -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { $0.finish(throwing: AIError.providerError(statusCode: 0, message: "LocalProvider not implemented. Coming in Phase 4.")) }
    }

    func reset() async {}
}
