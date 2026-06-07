import SwiftUI

struct SupportHubView: View {
    @Bindable var viewModel: SupportHubViewModel

    var body: some View {
        List {
            contactSection
            faqSection
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Help & Support")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("support.hub")
    }

    private var contactSection: some View {
        Section("Contact Us") {
            contactRow(
                icon: "message.fill", iconColor: FinColors.gain,
                title: "Live Chat", subtitle: "Avg. wait: 2 mins",
                action: {}
            )
            contactRow(
                icon: "phone.fill", iconColor: .blue,
                title: "Call Support", subtitle: "1800-123-4567 · Mon–Sat, 9 am–6 pm",
                action: {}
            )
            contactRow(
                icon: "ticket.fill", iconColor: FinColors.warning,
                title: "Submit a Ticket", subtitle: "Email response within 24 hours",
                action: { viewModel.openTicket() }
            )
        }
    }

    private var faqSection: some View {
        Section("Frequently Asked Questions") {
            ForEach(viewModel.faqs) { faq in
                FAQRow(faq: faq) { viewModel.toggleFAQ(id: faq.id) }
            }
        }
    }

    @ViewBuilder
    private func contactRow(
        icon: String,
        iconColor: Color,
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(iconColor)
                        .frame(width: 34, height: 34)
                    Image(systemName: icon)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .fontWeight(.medium)
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }
}

private struct FAQRow: View {
    let faq: SupportHubViewModel.FAQ
    let onToggle: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onToggle) {
                HStack(alignment: .top) {
                    Text(faq.question)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Image(systemName: faq.isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.top, 2)
                }
                .padding(.vertical, 4)
            }
            .buttonStyle(.plain)

            if faq.isExpanded {
                Text(faq.answer)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
                    .padding(.bottom, 4)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: faq.isExpanded)
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        SupportHubView(viewModel: SupportHubViewModel(onNavigate: { _ in }))
    }
}
#endif
