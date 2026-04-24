import SwiftUI

struct LegalTermsView: View {
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                ForEach(Self.sections, id: \.heading) { section in
                    LegalSectionBlock(heading: section.heading, description: section.body)
                }
            }
            .padding()
        }
        .navigationTitle("Terms & Conditions")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("legal.terms")
    }

    private struct Section {
        let heading: String
        let body: String
    }

    private static let sections: [Section] = [
        .init(heading: "1. Acceptance of Terms",
              body: "By accessing or using the FinVault application, you agree to be bound by these Terms and Conditions. If you do not agree with any part of these terms, you may not access or use our services."),
        .init(heading: "2. Description of Service",
              body: "FinVault provides personal finance management tools including account overview, transaction history, payment services, investment tracking, and related features. All services are available to registered users only and are subject to applicable laws and regulations in India."),
        .init(heading: "3. User Account Responsibility",
              body: "You are solely responsible for maintaining the confidentiality of your account credentials, device passcode, and biometric data. You agree to notify FinVault immediately of any unauthorised access to your account. We will not be liable for losses arising from unauthorised access caused by your failure to protect your credentials."),
        .init(heading: "4. Payment Services",
              body: "UPI, NEFT, IMPS, and other payment services are subject to RBI guidelines, NPCI rules, and bank partner terms. Transaction limits apply as specified in Payment Preferences. FinVault acts solely as a technology interface and does not hold, transfer, or guarantee user funds."),
        .init(heading: "5. Data Storage and Security",
              body: "Your financial data is encrypted using AES-256-GCM on your device. Encryption keys are stored in the device Secure Enclave under biometric access control. FinVault does not transmit unencrypted financial data. See our Privacy Policy for full details."),
        .init(heading: "6. Prohibited Conduct",
              body: "You may not use FinVault for money laundering, fraud, circumventing KYC norms, or any activity prohibited by applicable law. Reverse-engineering, tampering with, or distributing modified versions of the application is strictly prohibited."),
        .init(heading: "7. Intellectual Property",
              body: "All content, trademarks, logos, and software in FinVault are the property of FinVault Technologies Pvt. Ltd. or its licensors. No licence to use our intellectual property is granted beyond accessing the app for its intended purpose."),
        .init(heading: "8. Disclaimer of Warranties",
              body: "FinVault is provided 'as is' without warranties of any kind, express or implied. We do not warrant uninterrupted or error-free operation. Investment-related information displayed is for reference only and does not constitute financial advice."),
        .init(heading: "9. Limitation of Liability",
              body: "FinVault shall not be liable for indirect, incidental, consequential, or punitive damages arising from service interruptions, unauthorised access, third-party payment failures, or inaccurate market data, to the fullest extent permitted by law."),
        .init(heading: "10. Governing Law & Disputes",
              body: "These terms are governed by the laws of India. Any disputes arising hereunder shall be subject to the exclusive jurisdiction of competent courts in Bengaluru, Karnataka, India."),
        .init(heading: "11. Changes to Terms",
              body: "We reserve the right to modify these Terms at any time. Material changes will be notified via the app at least 7 days in advance. Continued use after the effective date constitutes acceptance of the revised terms."),
        .init(heading: "Last Updated",
              body: "24 April 2026"),
    ]
}

#if DEBUG
#Preview {
    NavigationStack { LegalTermsView() }
}
#endif
