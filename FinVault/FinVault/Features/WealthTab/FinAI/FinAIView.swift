import SwiftUI

struct FinAIView: View {
    @Bindable var viewModel: FinAIViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            AIChatView(
                messages: viewModel.messages,
                streamingText: viewModel.streamingText,
                isStreaming: viewModel.isStreaming,
                error: viewModel.error,
                showSuggestions: viewModel.showQuickActions,
                suggestions: viewModel.quickActions,
                suggestionTitle: "Ask FinAI",
                inputPlaceholder: "Ask about your portfolio…",
                onSend: { viewModel.send(text: $0) },
                onCancel: { viewModel.cancelStream() },
                onRetry: { viewModel.retry() },
                onSuggestion: { viewModel.sendQuickAction($0) }
            )
            .navigationTitle("FinAI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { viewModel.reset() } label: {
                        Image(systemName: "arrow.counterclockwise")
                    }
                    .disabled(viewModel.messages.isEmpty && !viewModel.isStreaming)
                }
            }
        }
    }
}

#if DEBUG
#Preview {
    FinAIView(viewModel: FinAIViewModel(
        provider: PreviewAIProvider(),
        context: FinAIContext(snapshot: MockPortfolioRepository.seed())
    ))
}

private actor PreviewAIProvider: AIProviding {
    func send(messages: [AIMessage], systemPrompt: String) async throws -> String {
        "Your portfolio is doing great!"
    }
    func stream(messages: [AIMessage], systemPrompt: String) async -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            Task {
                let response = "Your portfolio looks healthy! Net worth is growing steadily."
                for word in response.split(separator: " ") {
                    continuation.yield(String(word) + " ")
                    try? await Task.sleep(nanoseconds: 80_000_000)
                }
                continuation.finish()
            }
        }
    }
    func reset() async {}
}
#endif
