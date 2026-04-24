import Observation
import Foundation

@Observable
@MainActor
final class SupportHubViewModel {
    struct FAQ: Identifiable {
        let id: UUID
        let question: String
        let answer: String
        var isExpanded: Bool = false
    }

    private(set) var faqs: [FAQ] = SupportHubViewModel.seedFAQs()
    private let onNavigate: (ProfileRoute) -> Void

    init(onNavigate: @escaping (ProfileRoute) -> Void) {
        self.onNavigate = onNavigate
    }

    func toggleFAQ(id: UUID) {
        guard let i = faqs.firstIndex(where: { $0.id == id }) else { return }
        faqs[i].isExpanded.toggle()
    }

    func openTicket() { onNavigate(.supportTicket) }

    private static func seedFAQs() -> [FAQ] {
        [
            FAQ(id: UUID(),
                question: "How do I reset my UPI PIN?",
                answer: "Go to Profile → Payment Preferences and tap 'Reset UPI PIN'. Verify with Face ID to proceed."),
            FAQ(id: UUID(),
                question: "Why is my transaction pending?",
                answer: "Transactions can take up to 30 minutes during peak hours. Check the Transactions tab for the latest status."),
            FAQ(id: UUID(),
                question: "How do I freeze my card?",
                answer: "Open Accounts, tap your card, and use the 'Freeze Card' toggle. You can unfreeze it at any time."),
            FAQ(id: UUID(),
                question: "How do I update my KYC?",
                answer: "KYC updates require visiting a branch with valid photo ID. Contact support to schedule an appointment."),
            FAQ(id: UUID(),
                question: "How do I dispute a transaction?",
                answer: "Tap the transaction in your history and select 'Dispute'. Our team responds within 3 business days."),
            FAQ(id: UUID(),
                question: "What are the transfer limits?",
                answer: "NEFT: ₹10,00,000/day. IMPS: ₹5,00,000/transaction. UPI: ₹1,00,000/transaction by default. Adjust limits in Profile → Payment Preferences."),
            FAQ(id: UUID(),
                question: "How do I add a beneficiary?",
                answer: "Go to Profile → Beneficiaries and tap the '+' button. Biometric authentication is required for security."),
            FAQ(id: UUID(),
                question: "Is my data secure?",
                answer: "All sensitive data is encrypted using AES-GCM with a key stored in the Secure Enclave. We never store plaintext financial data."),
        ]
    }
}
