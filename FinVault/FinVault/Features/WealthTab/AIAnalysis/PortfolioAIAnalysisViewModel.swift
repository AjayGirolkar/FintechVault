import Foundation
import Observation
import OSLog

@Observable
@MainActor
final class PortfolioAIAnalysisViewModel {
    private(set) var analysisText: String = ""
    private(set) var streamingText: String = ""
    private(set) var isStreaming: Bool = false
    private(set) var error: AIError?

    private let provider: any AIProviding
    private let context: any AIContextProviding
    private var streamTask: Task<Void, Never>?
    private let logger = Logger(subsystem: "com.ajaygirolkar.fintechvault", category: "PortfolioAIAnalysisViewModel")

    init(provider: any AIProviding, context: any AIContextProviding) {
        self.provider = provider
        self.context = context
    }

    func analyzeIfNeeded() {
        guard analysisText.isEmpty, !isStreaming else { return }
        analyze()
    }

    func analyze() {
        streamTask?.cancel()
        error = nil
        analysisText = ""
        streamingText = ""
        isStreaming = true

        let request = """
        Generate the portfolio analysis now.
        Focus on the highest-impact next actions for the user.
        """
        let messages = [AIMessage(role: .user, content: request)]

        streamTask = Task {
            do {
                let asyncStream = await provider.stream(messages: messages, systemPrompt: context.systemPrompt)
                for try await chunk in asyncStream {
                    guard !Task.isCancelled else { break }
                    streamingText += chunk
                }
                if !Task.isCancelled {
                    analysisText = streamingText
                    streamingText = ""
                }
            } catch let aiError as AIError {
                logger.error("AI analysis stream error: \(aiError.technicalReason)")
                error = aiError
                streamingText = ""
            } catch {
                logger.error("AI analysis unexpected error: \(error)")
                self.error = .streamInterrupted
                streamingText = ""
            }
            isStreaming = false
        }
    }

    func cancel() {
        streamTask?.cancel()
        streamTask = nil
        isStreaming = false
        streamingText = ""
    }

    func retry() {
        guard !isStreaming else { return }
        analyze()
    }
}

