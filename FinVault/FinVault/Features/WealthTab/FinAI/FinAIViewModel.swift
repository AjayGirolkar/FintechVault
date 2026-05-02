import Foundation
import Observation
import OSLog

@Observable
@MainActor
final class FinAIViewModel {
    private(set) var messages: [AIMessage] = []
    private(set) var streamingText: String = ""
    private(set) var isStreaming: Bool = false
    private(set) var error: AIError?

    let context: any AIContextProviding
    private let provider: any AIProviding
    private var conversation = AIConversation()
    private var streamTask: Task<Void, Never>?
    private let logger = Logger(subsystem: "com.ajaygirolkar.fintechvault", category: "FinAIViewModel")

    var quickActions: [String] { context.quickActions }
    var showQuickActions: Bool { messages.isEmpty && !isStreaming }

    init(provider: any AIProviding, context: any AIContextProviding) {
        self.provider = provider
        self.context = context
    }

    func send(text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isStreaming else { return }
        enqueue(trimmed)
    }

    func sendQuickAction(_ action: String) {
        guard !isStreaming else { return }
        enqueue(action)
    }

    func cancelStream() {
        streamTask?.cancel()
        streamTask = nil
        isStreaming = false
        streamingText = ""
    }

    func retry() {
        guard let last = messages.last(where: { $0.role == .user }) else { return }
        // Remove last assistant turn if any, then resend user message
        if messages.last?.role == .assistant { messages.removeLast() }
        conversation.clear()
        messages.forEach { conversation.append($0) }
        error = nil
        stream()
    }

    func reset() {
        streamTask?.cancel()
        streamTask = nil
        messages.removeAll()
        streamingText = ""
        isStreaming = false
        error = nil
        conversation.clear()
        Task { await provider.reset() }
    }

    // MARK: - Private

    private func enqueue(_ text: String) {
        streamTask?.cancel()
        let userMsg = AIMessage(role: .user, content: text)
        messages.append(userMsg)
        conversation.append(userMsg)
        error = nil
        stream()
    }

    private func stream() {
        isStreaming = true
        streamingText = ""

        streamTask = Task {
            do {
                let asyncStream = await provider.stream(
                    messages: conversation.history,
                    systemPrompt: context.systemPrompt
                )
                for try await chunk in asyncStream {
                    guard !Task.isCancelled else { break }
                    streamingText += chunk
                }
                if !Task.isCancelled {
                    commitStreamingText()
                }
            } catch let aiError as AIError {
                logger.error("FinAI stream error: \(aiError.technicalReason)")
                error = aiError
                streamingText = ""
            } catch {
                logger.error("FinAI unexpected error: \(error)")
                self.error = .streamInterrupted
                streamingText = ""
            }
            isStreaming = false
        }
    }

    private func commitStreamingText() {
        guard !streamingText.isEmpty else { return }
        let assistantMsg = AIMessage(role: .assistant, content: streamingText)
        messages.append(assistantMsg)
        conversation.append(assistantMsg)
        streamingText = ""
    }
}
