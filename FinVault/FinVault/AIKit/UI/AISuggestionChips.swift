import SwiftUI

struct AISuggestionChips: View {
    let title: String
    let chips: [String]
    let onSelect: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .foregroundStyle(.tint)
                Text(title)
                    .font(.headline)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(chips, id: \.self) { chip in
                        Button { onSelect(chip) } label: {
                            Text(chip)
                                .font(.caption.weight(.medium))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(Capsule().fill(Color.accentColor.opacity(0.12)))
                                .foregroundStyle(.tint)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

#if DEBUG
#Preview {
    AISuggestionChips(
        title: "Ask FinAI",
        chips: ["Portfolio health?", "Rebalance tips", "SIP suggestions"],
        onSelect: { _ in }
    )
    .padding()
}
#endif
