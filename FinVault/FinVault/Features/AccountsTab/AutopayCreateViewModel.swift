import Observation
import Foundation

@Observable
@MainActor
final class AutopayCreateViewModel {
    var maxAmountText: String = ""
    var frequency: AutopayMandate.Frequency = .monthly
    var startDate: Date = Calendar.current.startOfDay(for: Date())
    var hasEndDate: Bool = false
    var endDate: Date = Calendar.current.date(byAdding: .year, value: 1, to: Date()) ?? Date()
    var isSubmitting: Bool = false
    var error: VaultError?
    var didSave: Bool = false

    let billerName: String
    let billerIcon: String
    private let billID: UUID
    private let useCase: any CreateAutopayMandateUseCasing
    var onDismiss: (() -> Void)?

    init(
        billID: UUID,
        billerName: String,
        billerIcon: String,
        useCase: any CreateAutopayMandateUseCasing
    ) {
        self.billID = billID
        self.billerName = billerName
        self.billerIcon = billerIcon
        self.useCase = useCase
    }

    var parsedAmount: Decimal? { Decimal(string: maxAmountText) }
    var isValid: Bool { (parsedAmount ?? 0) > 0 }

    var summaryText: String {
        let amount = parsedAmount.map {
            Money(amount: $0).formatted(locale: .init(identifier: "en_IN"))
        } ?? "₹0"
        let freq = frequency.displayName.lowercased()
        return "FinVault will debit up to \(amount) on the bill due date each \(freq). Disable any time."
    }

    func save() async {
        guard isValid, let amount = parsedAmount else { return }
        error = nil
        isSubmitting = true
        defer { isSubmitting = false }

        let request = NewMandateRequest(
            billID: billID,
            billerName: billerName,
            billerIcon: billerIcon,
            maxAmount: Money(amount: amount),
            frequency: frequency,
            startDate: startDate,
            endDate: hasEndDate ? endDate : nil
        )
        do {
            _ = try await useCase.execute(request)
            didSave = true
            onDismiss?()
        } catch VaultError.biometric(.userCancelled) {
            // silent: user declined
        } catch let err as VaultError {
            error = err
        } catch {
            self.error = .accounts(.mandateCreateFailed)
        }
    }
}
