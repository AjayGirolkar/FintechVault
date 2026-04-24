import Observation
import Foundation

@Observable
@MainActor
final class SupportTicketViewModel {
    enum Category: String, CaseIterable, Identifiable {
        case payment  = "Payment Issue"
        case account  = "Account Query"
        case security = "Security Concern"
        case card     = "Card Issue"
        case kyc      = "KYC / Compliance"
        case other    = "Other"

        var id: Self { self }
        var systemImage: String {
            switch self {
            case .payment:  return "indianrupeesign.circle"
            case .account:  return "person.circle"
            case .security: return "lock.shield"
            case .card:     return "creditcard"
            case .kyc:      return "doc.badge.checkmark"
            case .other:    return "ellipsis.circle"
            }
        }
    }

    enum SubmitState {
        case idle
        case submitting
        case submitted(ticketID: String)
        case failed(VaultError)
    }

    var category: Category = .payment
    var subject: String = ""
    var body: String = ""
    private(set) var submitState: SubmitState = .idle

    var canSubmit: Bool {
        !subject.trimmingCharacters(in: .whitespaces).isEmpty &&
        !body.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var isSubmitting: Bool {
        if case .submitting = submitState { return true }
        return false
    }

    func submit() async {
        guard canSubmit else { return }
        submitState = .submitting
        do {
            try await Task.sleep(nanoseconds: 1_200_000_000)
            let ticketID = "TKT-\(Int.random(in: 100_000...999_999))"
            submitState = .submitted(ticketID: ticketID)
        } catch {
            submitState = .failed(.validation(.unknown))
        }
    }

    func dismissError() { submitState = .idle }
}
