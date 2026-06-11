import Observation
import SwiftUI

@Observable
@MainActor
final class TransactionsTabCoordinator {
    var path: [TransactionsRoute] = []
    var sheet: TransactionsSheet?
    var transferCoordinator: TransferCoordinator?

    private let container: AppContainer
    var onTransferFinished: () -> Void

    init(container: AppContainer, onTransferFinished: @escaping () -> Void) {
        self.container = container
        self.onTransferFinished = onTransferFinished
    }

    // MARK: - Hero row actions

    func startScanAndPay() {
        sheet = .qrScanner
    }

    func startSendToUPIID(prefill: UPIPrefill? = nil) {
        path.append(.sendMoneyUPI(prefill: prefill))
    }

    func startBankTransfer() {
        transferCoordinator = TransferCoordinator(container: container) { [weak self] in
            self?.sheet = nil
            self?.transferCoordinator = nil
            self?.onTransferFinished()
        }
        sheet = .transfer
    }

    func startSendToContact() {
        path.append(.sendMoneyContact)
    }

    // MARK: - Category card actions

    func openBillsHome() { path.append(.billsHome) }
    func openRechargeHome() { path.append(.rechargeHome) }
    func openTravelHome() { path.append(.travelHome) }
    func openRequestMoney() { path.append(.requestMoney) }

    // MARK: - Navigation helpers

    func openBillersList(category: Biller.Category) {
        path.append(.billersList(category: category))
    }

    func openBillFetch(billerID: UUID, billerName: String, consumerNumberLabel: String) {
        path.append(.billFetch(billerID: billerID, billerName: billerName, consumerNumberLabel: consumerNumberLabel))
    }

    func presentBillPayment(fetchResult: BillFetchResult) {
        sheet = .billPaymentFlow(fetchResult: fetchResult)
    }

    func openRechargePlans(operatorID: UUID, operatorName: String, phone: String) {
        path.append(.rechargePlans(operatorID: operatorID, operatorName: operatorName, phone: phone))
    }

    func presentRechargeCheckout(plan: RechargePlan, phone: String) {
        sheet = .rechargeCheckout(plan: plan, phone: phone)
    }

    func openTrainSearch() { path.append(.trainSearch) }
    func openFlightSearch() { path.append(.flightSearch) }

    func openTrainResults(query: TrainSearchQuery) {
        path.append(.trainResults(query: query))
    }

    func openTrainBookingReview(option: TrainOption, classCode: TrainClass.Code) {
        path.append(.trainBookingReview(option: option, classCode: classCode))
    }

    func openFlightResults(query: FlightSearchQuery) {
        path.append(.flightResults(query: query))
    }

    func openFlightBookingReview(option: FlightOption) {
        path.append(.flightBookingReview(option: option))
    }

    func presentBookingConfirmation(booking: TravelBooking) {
        sheet = .bookingConfirmation(booking: booking)
    }

    func openHistory(filter: PaymentsFilter? = nil) {
        path.append(.historyAll(filter: filter))
    }

    func startSmartSearch() { sheet = .smartSearch }

    func openTransactionDetail(receipt: PaymentReceipt) {
        path.append(.transactionDetail(receipt: receipt))
    }

    func dismissSheet() { sheet = nil }

    func popToRoot() { path.removeAll() }

    // MARK: - QR result handler

    func handleScannedUPI(_ prefill: UPIPrefill) {
        sheet = .sendMoneyReview(prefill: prefill)
    }

    // MARK: - Home quick action bridge

    func openFromHomeQuickAction(_ action: HomeTabViewModel.QuickAction) {
        switch action {
        case .bank:       startBankTransfer()
        case .scanAndPay: startScanAndPay()
        case .upiID:      startSendToUPIID()
        case .contact:    startSendToContact()
        case .recharge:   openRechargeHome()
        case .bills:      openBillsHome()
        case .travel:     openTravelHome()
        case .request:    openRequestMoney()
        }
    }

    func openFromRecentPayee(_ payee: Beneficiary) {
        if let vpa = payee.vpa {
            startSendToUPIID(prefill: UPIPrefill(vpa: vpa, payeeName: payee.displayName, amount: nil, note: nil, transactionRef: nil, issuedAt: nil))
        } else {
            startSendToContact()
        }
    }

    // MARK: - Container access for sub-coordinators

    var appContainer: AppContainer { container }
}
