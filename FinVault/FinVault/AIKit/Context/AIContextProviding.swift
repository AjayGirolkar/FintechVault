import Foundation

/// Supplies domain-specific context to an AI provider.
/// Swap implementations to reuse AIKit in any domain:
///   - FinAIContext   → wealth / finance assistant
///   - HealthAIContext → health / fitness assistant (future)
///   - TravelAIContext → travel planning (future)
protocol AIContextProviding: Sendable {
    /// System prompt injected at the start of every conversation.
    var systemPrompt: String { get }

    /// One-tap suggestion chips shown before first user message.
    var quickActions: [String] { get }

    /// Preferred AI model identifier for this context.
    var preferredModel: String { get }

    /// Max tokens for responses in this context.
    var maxTokens: Int { get }
}

extension AIContextProviding {
    var preferredModel: String { "claude-haiku-4-5-20251001" }
    var maxTokens: Int { 1024 }
}
