import SwiftUI

struct TransactionsTabView: View {
    @Bindable var coordinator: TransactionsTabCoordinator

    var body: some View {
        NavigationStack(path: $coordinator.path) {
            TransactionsRootView(coordinator: coordinator)
                .navigationDestination(for: TransactionsRoute.self) { route in
                    destinationView(for: route)
                }
        }
        .sheet(item: $coordinator.sheet) { sheet in
            sheetView(for: sheet)
        }
    }

    @ViewBuilder
    private func destinationView(for route: TransactionsRoute) -> some View {
        switch route {
        case .sendMoneyUPI(let prefill):
            SendMoneyUPIView(
                viewModel: SendMoneyUPIViewModel(
                    prefill: prefill,
                    useCase: coordinator.appContainer.makePayViaUPIUseCase(),
                    accountsRepository: coordinator.appContainer.accountsRepository,
                    onSuccess: { receipt in coordinator.dismissSheet(); coordinator.popToRoot() },
                    onCancel: { coordinator.path.removeLast() }
                )
            )
        case .sendMoneyContact:
            SendMoneyContactView(
                viewModel: SendMoneyContactViewModel(
                    beneficiariesRepository: coordinator.appContainer.beneficiariesRepository,
                    onSelectPayee: { payee in
                        coordinator.path.removeLast()
                        coordinator.startSendToUPIID(prefill: payee.vpa.map {
                            UPIPrefill(vpa: $0, payeeName: payee.displayName, amount: nil, note: nil, transactionRef: nil, issuedAt: nil)
                        })
                    }
                )
            )
        case .requestMoney:
            RequestMoneyView(
                viewModel: RequestMoneyViewModel(
                    useCase: coordinator.appContainer.makeRequestMoneyUseCase(),
                    onSuccess: { _ in coordinator.popToRoot() }
                )
            )
        case .billsHome:
            BillsHomeView(
                viewModel: BillsHomeViewModel(
                    billersRepository: coordinator.appContainer.billersRepository,
                    onCategory: { coordinator.openBillersList(category: $0) },
                    onSavedBill: { coordinator.presentBillPayment(fetchResult: $0) }
                )
            )
        case .billersList(let category):
            BillersListView(
                viewModel: BillersListViewModel(
                    category: category,
                    billersRepository: coordinator.appContainer.billersRepository,
                    onBillerSelected: { biller in
                        coordinator.openBillFetch(billerID: biller.id, billerName: biller.name, consumerNumberLabel: biller.consumerNumberLabel)
                    }
                )
            )
        case .billFetch(let billerID, let billerName, let consumerNumberLabel):
            BillFetchView(
                viewModel: BillFetchViewModel(
                    billerID: billerID,
                    billerName: billerName,
                    consumerNumberLabel: consumerNumberLabel,
                    fetchBillUseCase: coordinator.appContainer.makeFetchBillUseCase(),
                    onFetched: { coordinator.presentBillPayment(fetchResult: $0) }
                )
            )
        case .rechargeHome:
            RechargeHomeView(
                viewModel: RechargeHomeViewModel(
                    operatorsRepository: coordinator.appContainer.operatorsRepository,
                    onProceed: { coordinator.openRechargePlans(operatorID: $0, operatorName: $1, phone: $2) }
                )
            )
        case .rechargePlans(let operatorID, let operatorName, let phone):
            RechargePlansView(
                viewModel: RechargePlansViewModel(
                    operatorID: operatorID,
                    operatorName: operatorName,
                    phone: phone,
                    operatorsRepository: coordinator.appContainer.operatorsRepository,
                    onPlanSelected: { coordinator.presentRechargeCheckout(plan: $0, phone: phone) }
                )
            )
        case .travelHome:
            TravelHomeView(coordinator: coordinator)
        case .trainSearch:
            TrainSearchView(
                viewModel: TrainSearchViewModel(
                    searchUseCase: coordinator.appContainer.makeSearchTrainsUseCase(),
                    onSearch: { coordinator.openTrainResults(query: $0) }
                )
            )
        case .trainResults(let query):
            TrainResultsView(
                viewModel: TrainResultsViewModel(
                    query: query,
                    searchUseCase: coordinator.appContainer.makeSearchTrainsUseCase(),
                    onSelectClass: { coordinator.openTrainBookingReview(option: $0, classCode: $1) }
                )
            )
        case .trainBookingReview(let option, let classCode):
            TrainBookingReviewView(
                viewModel: TrainBookingReviewViewModel(
                    option: option,
                    classCode: classCode,
                    accountsRepository: coordinator.appContainer.accountsRepository,
                    bookUseCase: coordinator.appContainer.makeBookTrainUseCase(),
                    onSuccess: { coordinator.presentBookingConfirmation(booking: $0) }
                )
            )
        case .flightSearch:
            FlightSearchView(
                viewModel: FlightSearchViewModel(
                    searchUseCase: coordinator.appContainer.makeSearchFlightsUseCase(),
                    onSearch: { coordinator.openFlightResults(query: $0) }
                )
            )
        case .flightResults(let query):
            FlightResultsView(
                viewModel: FlightResultsViewModel(
                    query: query,
                    searchUseCase: coordinator.appContainer.makeSearchFlightsUseCase(),
                    onSelectFlight: { coordinator.openFlightBookingReview(option: $0) }
                )
            )
        case .flightBookingReview(let option):
            FlightBookingReviewView(
                viewModel: FlightBookingReviewViewModel(
                    option: option,
                    accountsRepository: coordinator.appContainer.accountsRepository,
                    bookUseCase: coordinator.appContainer.makeBookFlightUseCase(),
                    onSuccess: { coordinator.presentBookingConfirmation(booking: $0) }
                )
            )
        case .historyAll(let filter):
            TransactionHistoryView(
                viewModel: TransactionHistoryViewModel(
                    loadHistoryUseCase: coordinator.appContainer.makeLoadTransactionHistoryUseCase(),
                    initialFilter: filter,
                    onReceiptTapped: { coordinator.openTransactionDetail(receipt: $0) }
                )
            )
        case .transactionDetail(let receipt):
            TransactionDetailView(receipt: receipt)
        }
    }

    @ViewBuilder
    private func sheetView(for sheet: TransactionsSheet) -> some View {
        switch sheet {
        case .transfer:
            if let tc = coordinator.transferCoordinator {
                TransferContainerView(coordinator: tc)
                    .interactiveDismissDisabled()
            }
        case .qrScanner:
            QRScannerView(
                onScanned: { prefill in
                    coordinator.dismissSheet()
                    coordinator.handleScannedUPI(prefill)
                },
                onCancel: { coordinator.dismissSheet() },
                scanUseCase: coordinator.appContainer.makeScanQRUseCase()
            )
            .interactiveDismissDisabled()
        case .sendMoneyReview(let prefill):
            NavigationStack {
                SendMoneyUPIView(
                    viewModel: SendMoneyUPIViewModel(
                        prefill: prefill,
                        useCase: coordinator.appContainer.makePayViaUPIUseCase(),
                        accountsRepository: coordinator.appContainer.accountsRepository,
                        onSuccess: { _ in coordinator.dismissSheet() },
                        onCancel: { coordinator.dismissSheet() }
                    )
                )
            }
        case .billPaymentFlow(let fetchResult):
            NavigationStack {
                BillPaymentView(
                    viewModel: BillPaymentViewModel(
                        fetchResult: fetchResult,
                        payBillUseCase: coordinator.appContainer.makePayBillUseCase(),
                        accountsRepository: coordinator.appContainer.accountsRepository,
                        onSuccess: { _ in coordinator.dismissSheet() },
                        onCancel: { coordinator.dismissSheet() }
                    )
                )
            }
            .interactiveDismissDisabled()
        case .rechargeCheckout(let plan, let phone):
            NavigationStack {
                RechargeCheckoutView(
                    viewModel: RechargeCheckoutViewModel(
                        plan: plan,
                        phone: phone,
                        rechargeUseCase: coordinator.appContainer.makeRechargeUseCase(),
                        accountsRepository: coordinator.appContainer.accountsRepository,
                        onSuccess: { _ in coordinator.dismissSheet() },
                        onCancel: { coordinator.dismissSheet() }
                    )
                )
            }
            .interactiveDismissDisabled()
        case .bookingConfirmation(let booking):
            BookingConfirmationView(
                booking: booking,
                onDone: { coordinator.dismissSheet(); coordinator.popToRoot() }
            )
        case .smartSearch:
            SmartSearchView(viewModel: coordinator.appContainer.makeSmartSearchViewModel())
        }
    }
}

#if DEBUG
#Preview {
    TransactionsTabView(coordinator: TransactionsTabCoordinator(container: AppContainer(launchArguments: []), onTransferFinished: {}))
}
#endif
