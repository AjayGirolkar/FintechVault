import SwiftUI

struct PortfolioAIAnalysisView: View {
    @Bindable var viewModel: PortfolioAIAnalysisViewModel

    private var attributedAnalysis: AttributedString {
        let text = viewModel.analysisText.isEmpty ? viewModel.streamingText : viewModel.analysisText
        return (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if viewModel.isStreaming || !viewModel.streamingText.isEmpty {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Generating AI analysis…")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Cancel") { viewModel.cancel() }
                            .font(.footnote.weight(.semibold))
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(.secondarySystemBackground)))
                }

                if let error = viewModel.error {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(error.localizedDescription)
                            .font(.subheadline.weight(.semibold))
                        Button("Try again") { viewModel.retry() }
                            .font(.subheadline.weight(.semibold))
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(.secondarySystemBackground)))
                }

                if !viewModel.analysisText.isEmpty || !viewModel.streamingText.isEmpty {
                    Text(attributedAnalysis)
                        .font(.subheadline)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(.secondarySystemBackground)))
                } else if !viewModel.isStreaming && viewModel.error == nil {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("AI portfolio analysis")
                            .font(.headline)
                        Text("Get a concise summary, risks, and suggested next actions based on your current portfolio snapshot.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Button {
                            viewModel.analyze()
                        } label: {
                            Text("Analyze now")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(.secondarySystemBackground)))
                }

                Text("Not financial advice. FinVault is a tracking app and does not execute trades.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(16)
        }
        .navigationTitle("AI Analysis")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    viewModel.analyze()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .accessibilityLabel("Refresh AI analysis")
                .disabled(viewModel.isStreaming)
            }
        }
        .task { viewModel.analyzeIfNeeded() }
        .accessibilityIdentifier("wealth.aiAnalysis.view")
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        PortfolioAIAnalysisView(viewModel: PortfolioAIAnalysisViewModel(
            provider: PreviewAIProvider(),
            context: PortfolioAIAnalysisContext(snapshot: MockPortfolioRepository.seed())
        ))
    }
}

private actor PreviewAIProvider: AIProviding {
    func send(messages: [AIMessage], systemPrompt: String) async throws -> String {
        "• Summary\n• Actions\n"
    }
    func stream(messages: [AIMessage], systemPrompt: String) async -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            Task {
                let response = """
                **Snapshot summary**
                - Net worth is stable; short-term movement is normal.

                **What to do next (top 3 actions)**
                - [ ] Review allocation vs your risk appetite
                - [ ] Check goal funding gaps
                - [ ] Set / adjust SIPs based on surplus

                **Disclaimers**
                Not financial advice. FinVault is a tracking app and does not execute trades.
                """
                for chunk in response.split(separator: " ") {
                    continuation.yield(String(chunk) + " ")
                    try? await Task.sleep(nanoseconds: 60_000_000)
                }
                continuation.finish()
            }
        }
    }
    func reset() async {}
}
#endif

