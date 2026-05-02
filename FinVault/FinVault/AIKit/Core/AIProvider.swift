import Foundation

/// Abstraction over any AI text generation provider.
/// Conforming types should be actors or otherwise thread-safe.
protocol AIProviding: Sendable {
    /// Send messages and receive a complete response.
    func send(messages: [AIMessage], systemPrompt: String) async throws -> String

    /// Send messages and receive a streaming response chunk by chunk.
    func stream(messages: [AIMessage], systemPrompt: String) async -> AsyncThrowingStream<String, Error>

    /// Clear any provider-internal state (e.g., cached sessions).
    func reset() async
}
