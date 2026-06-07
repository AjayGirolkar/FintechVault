import SwiftUI

struct LegalHubView: View {
    let onNavigate: (ProfileRoute) -> Void

    var body: some View {
        List {
            Section {
                legalRow(
                    "Terms & Conditions",
                    icon: "doc.plaintext.fill",
                    iconColor: .blue
                ) { onNavigate(.legalTerms) }

                legalRow(
                    "Privacy Policy",
                    icon: "hand.raised.fill",
                    iconColor: .purple
                ) { onNavigate(.legalPrivacyPolicy) }

                legalRow(
                    "Open Source Licences",
                    icon: "books.vertical.fill",
                    iconColor: FinColors.warning
                ) { onNavigate(.legalLicences) }
            } footer: {
                Text("FinVault v1.0 · © 2026 FinVault Technologies Pvt. Ltd. All rights reserved.")
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Legal")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("legal.hub")
    }

    @ViewBuilder
    private func legalRow(
        _ title: String,
        icon: String,
        iconColor: Color,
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
                Text(title)
                    .fontWeight(.medium)
                    .foregroundStyle(.primary)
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

#if DEBUG
#Preview {
    NavigationStack {
        LegalHubView(onNavigate: { _ in })
    }
}
#endif
