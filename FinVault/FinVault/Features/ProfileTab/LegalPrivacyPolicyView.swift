import SwiftUI

struct LegalPrivacyPolicyView: View {
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                ForEach(Self.sections, id: \.heading) { section in
                    LegalSectionBlock(heading: section.heading, description: section.body)
                }
            }
            .padding()
        }
        .navigationTitle("Privacy Policy")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("legal.privacy")
    }

    private struct Section {
        let heading: String
        let body: String
    }

    private static let sections: [Section] = [
        .init(heading: "Our Commitment",
              body: "FinVault is built privacy-first. Sensitive financial data is encrypted on your device and never stored in plaintext on our servers. This policy explains what data we collect, why, and how it is protected."),
        .init(heading: "1. Data We Collect",
              body: "We collect minimal data: account identifiers, anonymised usage analytics (screen views, crash reports), and device attestation tokens for fraud prevention. We do not collect your transaction amounts, beneficiary details, account balances, or Aadhaar/PAN numbers on our servers."),
        .init(heading: "2. Device-Side Encryption",
              body: "All PII (name, email, phone, addresses) and financial data is encrypted using AES-256-GCM before leaving the app's memory. Encryption keys are stored in the iOS Secure Enclave under Face ID / Touch ID access control and never leave the device."),
        .init(heading: "3. Analytics & Crash Reporting",
              body: "We use first-party, privacy-preserving analytics to understand which features are used most. All analytics data is aggregated and anonymised before transmission. No individual user behaviour is tracked or sold to third parties."),
        .init(heading: "4. Biometric Data",
              body: "FinVault uses Face ID / Touch ID for authentication and sensitive operations. Biometric data is processed entirely by iOS and never accessed or stored by FinVault. The app only receives a success or failure result from the operating system."),
        .init(heading: "5. Data Sharing",
              body: "We do not sell, rent, or trade your personal data. Data is shared only with regulated banking partners strictly as required to process your payment instructions, and only under contractual data-processing agreements compliant with applicable law."),
        .init(heading: "6. Data Retention",
              body: "Transaction records are retained for 7 years as required by RBI guidelines. Analytics data is retained for 90 days. You may request deletion of your account and associated data at any time from Profile → Privacy & Data."),
        .init(heading: "7. Your Rights",
              body: "Under the Digital Personal Data Protection Act 2023, you have the right to access, correct, and erase your personal data. You may also withdraw consent for analytics at any time from Profile → App Settings → Notifications."),
        .init(heading: "8. Security Measures",
              body: "We implement App Attest (device integrity verification), certificate pinning, biometric re-authentication for sensitive operations, and an append-only audit log. Our security posture is reviewed periodically by independent auditors."),
        .init(heading: "9. Contact",
              body: "For privacy-related queries, contact our Data Protection Officer at privacy@finvault.in or write to: FinVault Technologies Pvt. Ltd., 12th Floor, Prestige Tech Park, Marathahalli, Bengaluru – 560 037."),
        .init(heading: "Last Updated",
              body: "24 April 2026"),
    ]
}

#if DEBUG
#Preview {
    NavigationStack { LegalPrivacyPolicyView() }
}
#endif
