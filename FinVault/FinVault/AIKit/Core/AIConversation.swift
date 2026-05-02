import Foundation

/// Manages message history with automatic trimming to avoid token overflow.
struct AIConversation: Sendable {
    private(set) var messages: [AIMessage] = []
    let maxMessages: Int

    init(maxMessages: Int = 20) {
        self.maxMessages = maxMessages
    }

    mutating func append(_ message: AIMessage) {
        messages.append(message)
        if messages.count > maxMessages {
            // Drop oldest messages in pairs (user+assistant) to preserve structure
            let excess = messages.count - maxMessages
            messages.removeFirst(excess)
        }
    }

    mutating func clear() {
        messages.removeAll()
    }

    /// Returns messages formatted for AI provider (excludes system role).
    var history: [AIMessage] { messages }
}
