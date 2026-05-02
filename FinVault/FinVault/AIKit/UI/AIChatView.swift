import SwiftUI

/// Reusable chat shell. Owns scroll + auto-scroll; delegates all logic to caller via closures.
struct AIChatView: View {
    let messages: [AIMessage]
    let streamingText: String
    let isStreaming: Bool
    let error: AIError?
    let showSuggestions: Bool
    let suggestions: [String]
    var suggestionTitle: String = "Ask AI"
    var inputPlaceholder: String = "Message…"
    let onSend: (String) -> Void
    var onCancel: (() -> Void)? = nil
    let onRetry: () -> Void
    let onSuggestion: (String) -> Void

    var body: some View {
        VStack(spacing: 0) {
            messageList
            Divider()
            AIInputBar(
                isStreaming: isStreaming,
                placeholder: inputPlaceholder,
                onSend: onSend,
                onCancel: onCancel
            )
        }
    }

    // MARK: - Message list

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if showSuggestions {
                        AISuggestionChips(
                            title: suggestionTitle,
                            chips: suggestions,
                            onSelect: onSuggestion
                        )
                        .padding(.top, 20)
                        .padding(.horizontal, 16)
                    }
                    ForEach(messages) { msg in
                        AIMessageBubble(message: msg)
                            .id(msg.id)
                    }
                    if isStreaming {
                        streamingBubble.id("streaming")
                    }
                    if let error {
                        errorBanner(error)
                            .padding(.horizontal, 16)
                    }
                    Color.clear.frame(height: 8).id("bottom")
                }
                .padding(.top, 8)
            }
            .onChange(of: messages.count) { _, _ in
                withAnimation { proxy.scrollTo("bottom") }
            }
            .onChange(of: streamingText) { _, _ in
                proxy.scrollTo("streaming")
            }
        }
    }

    // MARK: - Streaming bubble

    private var streamingBubble: some View {
        HStack(alignment: .bottom, spacing: 8) {
            AIAssistantAvatar()
            Group {
                if streamingText.isEmpty {
                    AITypingIndicator()
                } else {
                    Text(streamingText)
                        .font(.subheadline)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(.secondarySystemBackground))
            )
            .frame(maxWidth: 280, alignment: .leading)
            Spacer(minLength: 40)
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Error banner

    private func errorBanner(_ error: AIError) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(error.errorDescription ?? "Something went wrong.")
                .font(.caption)
                .foregroundStyle(.primary)
            Spacer()
            Button("Retry") { onRetry() }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tint)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
    }
}
