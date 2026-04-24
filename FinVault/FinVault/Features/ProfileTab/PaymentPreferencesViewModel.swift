import Observation
import Foundation
import os

@Observable
@MainActor
final class PaymentPreferencesViewModel {
    enum State {
        case loading
        case loaded
        case saving
        case error(VaultError)
    }

    private(set) var state: State = .loading
    var isSaved: Bool = false

    var defaultUPIID: String = ""
    var perTransactionLimitText: String = ""
    var dailyLimitText: String = ""
    var otpThresholdText: String = ""
    var errorAlert: VaultError?

    private let loadUseCase: any LoadProfileUseCasing
    private let updateUseCase: any UpdatePaymentPreferencesUseCasing

    init(
        loadUseCase: any LoadProfileUseCasing,
        updateUseCase: any UpdatePaymentPreferencesUseCasing
    ) {
        self.loadUseCase = loadUseCase
        self.updateUseCase = updateUseCase
    }

    func onAppear() async {
        state = .loading
        do {
            let snapshot = try await loadUseCase.execute()
            let prefs = snapshot.paymentPreferences
            defaultUPIID = prefs.defaultUPIID
            perTransactionLimitText = formatAmount(prefs.perTransactionLimit)
            dailyLimitText = formatAmount(prefs.dailyLimit)
            otpThresholdText = formatAmount(prefs.largeAmountOTPThreshold)
            state = .loaded
        } catch let e as VaultError {
            state = .error(e)
        } catch {
            state = .error(.validation(.unknown))
        }
    }

    func save() async {
        guard case .loaded = state else { return }
        guard
            let perTxn = parseAmount(perTransactionLimitText),
            let daily = parseAmount(dailyLimitText),
            let otp = parseAmount(otpThresholdText),
            !defaultUPIID.trimmingCharacters(in: .whitespaces).isEmpty
        else {
            errorAlert = .validation(.missingField)
            return
        }

        state = .saving
        do {
            let prefs = PaymentPreferences(
                defaultUPIID: defaultUPIID.trimmingCharacters(in: .whitespaces),
                perTransactionLimit: Money(amount: perTxn),
                dailyLimit: Money(amount: daily),
                largeAmountOTPThreshold: Money(amount: otp)
            )
            try await updateUseCase.execute(preferences: prefs)
            isSaved = true
            state = .loaded
            Logger.ui.info("payment preferences updated")
        } catch let e as VaultError {
            state = .loaded
            errorAlert = e
        } catch {
            state = .loaded
            errorAlert = .validation(.unknown)
        }
    }

    private func formatAmount(_ money: Money) -> String {
        "\(money.amount)"
    }

    private func parseAmount(_ text: String) -> Decimal? {
        Decimal(string: text.trimmingCharacters(in: .whitespaces))
    }
}
