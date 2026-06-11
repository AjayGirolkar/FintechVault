import Foundation

enum TransactionsRoute: Hashable {
    case sendMoneyUPI(prefill: UPIPrefill? = nil)
    case sendMoneyContact
    case requestMoney
    case billsHome
    case billersList(category: Biller.Category)
    case billFetch(billerID: UUID, billerName: String, consumerNumberLabel: String)
    case rechargeHome
    case rechargePlans(operatorID: UUID, operatorName: String, phone: String)
    case travelHome
    case trainSearch
    case trainResults(query: TrainSearchQuery)
    case trainBookingReview(option: TrainOption, classCode: TrainClass.Code)
    case flightSearch
    case flightResults(query: FlightSearchQuery)
    case flightBookingReview(option: FlightOption)
    case historyAll(filter: PaymentsFilter? = nil)
    case transactionDetail(receipt: PaymentReceipt)
}

enum TransactionsSheet: Identifiable, Hashable {
    case qrScanner
    case transfer
    case billPaymentFlow(fetchResult: BillFetchResult)
    case rechargeCheckout(plan: RechargePlan, phone: String)
    case bookingConfirmation(booking: TravelBooking)
    case sendMoneyReview(prefill: UPIPrefill)
    case smartSearch

    var id: String {
        switch self {
        case .qrScanner:                    return "qrScanner"
        case .transfer:                     return "transfer"
        case .billPaymentFlow(let r):       return "bill-\(r.billID)"
        case .rechargeCheckout(let p, _):   return "recharge-\(p.id)"
        case .bookingConfirmation(let b):   return "booking-\(b.id)"
        case .sendMoneyReview(let p):       return "sendReview-\(p.vpa)"
        case .smartSearch:                  return "smartSearch"
        }
    }
}
