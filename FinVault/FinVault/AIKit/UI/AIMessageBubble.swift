import SwiftUI

struct AIMessageBubble: View {
    let message: AIMessage

    private var attributedContent: AttributedString {
        (try? AttributedString(markdown: message.content, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(message.content)
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if message.role == .assistant {
                AIAssistantAvatar()
            } else {
                Spacer(minLength: 40)
            }
            Text(attributedContent)
                .font(.subheadline)
                .textSelection(.enabled)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(message.role == .user
                              ? Color.accentColor
                              : Color(.secondarySystemBackground))
                )
                .foregroundStyle(message.role == .user ? .white : .primary)
                .frame(maxWidth: 280, alignment: message.role == .user ? .trailing : .leading)
            if message.role == .assistant {
                Spacer(minLength: 40)
            }
        }
        .padding(.horizontal, 16)
    }
}

// Shared avatar used by AIMessageBubble and AIChatView streaming bubble.
struct AIAssistantAvatar: View {
    var body: some View {
        Image(systemName: "sparkles")
            .font(.caption.weight(.bold))
            .foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(Circle().fill(Color.accentColor))
    }
}

#if DEBUG
#Preview {
    VStack(spacing: 12) {
        AIMessageBubble(message: AIMessage(role: .user, content: "What's my net worth?"))
        AIMessageBubble(message: AIMessage(role: .assistant, content: "Your net worth is **₹12.4 L**, up *3.2%* this month."))
    }
    .padding(.vertical)
}
#endif
