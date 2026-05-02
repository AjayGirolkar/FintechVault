import SwiftUI

struct AIInputBar: View {
    let isStreaming: Bool
    var placeholder: String = "Message…"
    let onSend: (String) -> Void
    var onCancel: (() -> Void)? = nil

    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 10) {
            TextField(placeholder, text: $text, axis: .vertical)
                .lineLimit(1...4)
                .font(.subheadline)
                .focused($focused)
                .disabled(isStreaming)
                .submitLabel(.send)
                .onSubmit { send() }

            Button(action: isStreaming ? cancel : send) {
                Image(systemName: isStreaming ? "stop.circle.fill" : "arrow.up.circle.fill")
                    .font(.title2)
                    .foregroundStyle(buttonEnabled ? Color.accentColor : .secondary)
            }
            .disabled(!buttonEnabled)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
    }

    private var canSend: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var buttonEnabled: Bool { canSend || isStreaming }

    private func send() {
        guard canSend, !isStreaming else { return }
        let msg = text.trimmingCharacters(in: .whitespacesAndNewlines)
        text = ""
        onSend(msg)
    }

    private func cancel() { onCancel?() }
}

#if DEBUG
#Preview {
    VStack {
        Spacer()
        Divider()
        AIInputBar(isStreaming: false, placeholder: "Ask about your portfolio…", onSend: { _ in })
    }
}
#endif
