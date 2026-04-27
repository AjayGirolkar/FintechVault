import SwiftUI
import Observation
import os

@Observable
@MainActor
final class PaymentViewModel {

    // MARK: - Selection

    var selectedPaymentMethod: PaymentMethodType = .card
    var selectedCardType: CardType = .credit
    var selectedUPIApp: UPIApp?
    var selectedBank: BankName?
    var selectedWallet: WalletProvider?

    // MARK: - Card

    var cardNumber: String = ""
    var cardHolderName: String = ""
    var expiryMonth: String = ""
    var expiryYear: String = ""
    var cvv: String = ""

    // MARK: - UPI

    var upiId: String = ""

    // MARK: - Bank Transfer

    var bankAccountNumber: String = ""
    var confirmBankAccountNumber: String = ""
    var ifscCode: String = ""
    var beneficiaryName: String = ""

    // MARK: - Bill Payment

    var selectedBillerCategory: BillerCategory = .electricity
    var selectedBiller: String = ""
    var billerCustomerId: String = ""

    // MARK: - State

    var isProcessing = false
    var paymentStatus: PaymentStatus?
    var errorMessage: String?
    var showSuccessScreen = false
    var currentOrderId: String?
    var currentPaymentId: String?
    var currentReceipt: PaymentReceipt?

    // MARK: - Saved Cards

    var savedCards: [SavedCard] = []
    var selectedSavedCard: SavedCard?
    var showAddNewCard = false

    // MARK: - Static

    let amount: Double
    let currency: String

    // MARK: - Dependencies

    private let paymentService: PaymentGatewayProtocol
    private static let logger = Logger(subsystem: "com.ajaygirolkar.fintechvault", category: "payment")

    // MARK: - Init

    init(amount: Double,
         currency: String = "INR",
         paymentService: PaymentGatewayProtocol = RazorpayService()) {
        self.amount = amount
        self.currency = currency
        self.paymentService = paymentService
        loadSavedCards()
    }

    // MARK: - Computed

    var formattedAmount: String {
        currency == "INR" ? "₹\(String(format: "%.2f", amount))" : "$\(String(format: "%.2f", amount))"
    }

    var isCardFormValid: Bool {
        if selectedSavedCard != nil { return true }
        return !cardNumber.isEmpty && cardNumber.count == 16
            && !cardHolderName.isEmpty
            && !expiryMonth.isEmpty && !expiryYear.isEmpty
            && cvv.count == 3
    }

    var isUPIFormValid: Bool {
        !upiId.isEmpty && upiId.contains("@")
    }

    var isNetBankingFormValid: Bool { selectedBank != nil }

    var isWalletFormValid: Bool { selectedWallet != nil }

    var isBankTransferFormValid: Bool {
        !bankAccountNumber.isEmpty
            && bankAccountNumber == confirmBankAccountNumber
            && ifscCode.count == 11
            && !beneficiaryName.isEmpty
    }

    var isBillPaymentFormValid: Bool {
        !selectedBiller.isEmpty && !billerCustomerId.isEmpty
    }

    var canProceedWithPayment: Bool {
        // When Razorpay is available, its checkout UI handles all method-specific entry
        if RazorpayManager.isAvailable { return true }
        switch selectedPaymentMethod {
        case .card:         return isCardFormValid
        case .upi:          return selectedUPIApp != nil || isUPIFormValid
        case .netBanking:   return isNetBankingFormValid
        case .wallet:       return isWalletFormValid
        case .bankTransfer: return isBankTransferFormValid
        case .billPayment:  return isBillPaymentFormValid
        }
    }

    // MARK: - Methods

    func loadSavedCards() {
        savedCards = [
            SavedCard(type: .credit, lastFourDigits: "4242", cardHolderName: "Ajay Girolkar",
                      expiryMonth: "12", expiryYear: "25", bankName: "HDFC Bank"),
            SavedCard(type: .debit,  lastFourDigits: "5678", cardHolderName: "Ajay Girolkar",
                      expiryMonth: "08", expiryYear: "26", bankName: "ICICI Bank")
        ]
    }

    func selectPaymentMethod(_ method: PaymentMethodType) {
        selectedPaymentMethod = method
        errorMessage = nil
    }

    func processPayment() async {
        isProcessing = true
        errorMessage = nil
        paymentStatus = .processing

        do {
            let receipt = "receipt_\(UUID().uuidString.prefix(10))"
            let order = try await paymentService.createOrder(amount: amount, currency: currency, receipt: receipt)
            currentOrderId = order.id
            Self.logger.info("Order created: \(order.id, privacy: .private)")

            let paymentDetails = preparePaymentDetails()
            let result = try await paymentService.processPayment(
                order: order,
                paymentMethod: selectedPaymentMethod,
                paymentDetails: paymentDetails
            )
            currentPaymentId = result.paymentId

            if result.isSuccess, let paymentId = result.paymentId {
                let signature = result.signature ?? ""
                if !signature.isEmpty && PaymentConfiguration.Backend.isEnabled {
                    // Full server-side signature verification
                    let verified = try await paymentService.verifyPayment(
                        orderId: order.id, paymentId: paymentId, signature: signature
                    )
                    if verified {
                        paymentStatus = .succeeded
                        currentReceipt = buildReceipt(paymentId: paymentId, orderId: order.id)
                        showSuccessScreen = true
                        Self.logger.info("Payment verified: \(paymentId, privacy: .private)")
                    } else {
                        paymentStatus = .failed
                        errorMessage = "Payment verification failed"
                    }
                } else {
                    // Dev/test mode: trust Razorpay success callback directly
                    paymentStatus = .succeeded
                    currentReceipt = buildReceipt(paymentId: paymentId, orderId: order.id)
                    showSuccessScreen = true
                    Self.logger.info("Payment accepted (dev mode): \(paymentId, privacy: .private)")
                }
            } else {
                paymentStatus = .failed
                errorMessage = result.errorMessage ?? "Payment failed"
                Self.logger.error("Payment failed: \(result.errorMessage ?? "unknown", privacy: .public)")
            }

        } catch let error as PaymentGatewayError {
            paymentStatus = .failed
            errorMessage = error.errorDescription
            Self.logger.error("Gateway error: \(error.localizedDescription, privacy: .public)")
        } catch {
            paymentStatus = .failed
            errorMessage = "An unexpected error occurred"
            Self.logger.error("Unexpected error: \(error.localizedDescription, privacy: .public)")
        }

        isProcessing = false
    }

    func resetPayment() {
        isProcessing = false
        paymentStatus = nil
        errorMessage = nil
        showSuccessScreen = false
        currentReceipt = nil
    }

    func formatCardNumber(_ input: String) -> String {
        let digits = String(input.filter(\.isNumber).prefix(16))
        var formatted = ""
        for (i, c) in digits.enumerated() {
            if i > 0 && i % 4 == 0 { formatted += " " }
            formatted.append(c)
        }
        return formatted
    }

    func formatExpiryDate(_ input: String) -> String {
        let digits = String(input.filter(\.isNumber).prefix(4))
        guard digits.count >= 2 else { return digits }
        let month = String(digits.prefix(2))
        let year = String(digits.dropFirst(2))
        return year.isEmpty ? month : "\(month)/\(year)"
    }

    // MARK: - Private

    private func preparePaymentDetails() -> PaymentDetails {
        var details = PaymentDetails()
        details.customerEmail = "ajaygirolkar@gmail.com" // TODO: pull from UserProfile
        details.customerPhone = "+919876543210"           // TODO: pull from UserProfile

        switch selectedPaymentMethod {
        case .card:
            if let saved = selectedSavedCard {
                details.cardHolderName = saved.cardHolderName
                details.cardNumber = saved.lastFourDigits
            } else {
                details.cardNumber = cardNumber.replacingOccurrences(of: " ", with: "")
                details.cardHolderName = cardHolderName
                details.expiryMonth = expiryMonth
                details.expiryYear = expiryYear
                details.cvv = cvv
            }
            details.customerName = details.cardHolderName ?? "Customer"

        case .upi:
            details.upiApp = selectedUPIApp
            if !upiId.isEmpty { details.upiId = upiId }
            details.customerName = "Customer"

        case .netBanking:
            details.bankCode = getBankCode(for: selectedBank)
            details.customerName = "Customer"

        case .wallet:
            details.walletProvider = getWalletCode(for: selectedWallet)
            details.customerName = "Customer"

        case .bankTransfer:
            details.bankAccountNumber = bankAccountNumber
            details.ifscCode = ifscCode
            details.beneficiaryName = beneficiaryName
            details.customerName = beneficiaryName

        case .billPayment:
            details.billerCategory = selectedBillerCategory.rawValue
            details.billerName = selectedBiller
            details.billerCustomerId = billerCustomerId
            details.customerName = "Customer"
        }

        return details
    }

    private func buildReceipt(paymentId: String, orderId: String) -> PaymentReceipt {
        let kind: PaymentReceipt.Kind = {
            switch selectedPaymentMethod {
            case .upi:                      return .upiSend
            case .netBanking, .bankTransfer: return .bankTransfer
            case .card, .wallet, .billPayment: return .billPayment
            }
        }()

        let counterparty: String = {
            switch selectedPaymentMethod {
            case .card:         return cardHolderName.isEmpty ? "Card Payment" : cardHolderName
            case .upi:          return upiId.isEmpty ? (selectedUPIApp?.rawValue ?? "UPI") : upiId
            case .netBanking:   return selectedBank?.rawValue ?? "Net Banking"
            case .wallet:       return selectedWallet?.rawValue ?? "Wallet"
            case .bankTransfer: return beneficiaryName.isEmpty ? "Bank Transfer" : beneficiaryName
            case .billPayment:  return selectedBiller.isEmpty ? "Bill Payment" : selectedBiller
            }
        }()

        let suffix: String = {
            switch selectedPaymentMethod {
            case .card:
                let digits = cardNumber.filter(\.isNumber)
                return digits.count >= 4 ? String(digits.suffix(4)) : "••••"
            case .bankTransfer:
                return bankAccountNumber.count >= 4 ? String(bankAccountNumber.suffix(4)) : "••••"
            default:
                return "••••"
            }
        }()

        return PaymentReceipt(
            id: UUID(),
            kind: kind,
            amount: Money(amount: Decimal(amount), currencyCode: currency),
            counterpartyName: counterparty,
            referenceID: paymentId,
            note: nil,
            completedAt: Date(),
            sourceAccountSuffix: suffix
        )
    }

    private func getBankCode(for bank: BankName?) -> String {
        switch bank {
        case .sbi:    return "SBIN"
        case .hdfc:   return "HDFC"
        case .icici:  return "ICIC"
        case .axis:   return "UTIB"
        case .kotak:  return "KKBK"
        case .pnb:    return "PUNB"
        case .bob:    return "BARB"
        case .canara: return "CNRB"
        case .yes:    return "YESB"
        case .idfc:   return "IDFB"
        case .other, .none: return "OTHER"
        }
    }

    private func getWalletCode(for wallet: WalletProvider?) -> String {
        switch wallet {
        case .paytm:      return "paytm"
        case .phonePe:    return "phonepe"
        case .amazonPay:  return "amazonpay"
        case .mobikwik:   return "mobikwik"
        case .freecharge: return "freecharge"
        case .other, .none: return "other"
        }
    }
}

// MARK: - BillerCategory

enum BillerCategory: String, CaseIterable, Identifiable {
    case electricity = "Electricity"
    case dth = "DTH"
    case gas = "Gas"
    case water = "Water"
    case broadband = "Broadband"
    case postpaid = "Postpaid"
    case insurance = "Insurance"
    case creditCard = "Credit Card"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .electricity: return "bolt.fill"
        case .dth:         return "tv.fill"
        case .gas:         return "flame.fill"
        case .water:       return "drop.fill"
        case .broadband:   return "wifi"
        case .postpaid:    return "phone.fill"
        case .insurance:   return "shield.fill"
        case .creditCard:  return "creditcard.fill"
        }
    }

    var color: Color {
        switch self {
        case .electricity: return .yellow
        case .dth:         return .purple
        case .gas:         return .orange
        case .water:       return .blue
        case .broadband:   return .green
        case .postpaid:    return .teal
        case .insurance:   return .red
        case .creditCard:  return .indigo
        }
    }

    var billers: [String] {
        switch self {
        case .electricity: return ["MSEDCL", "BESCOM", "TNEB", "UPPCL", "WBSEDCL"]
        case .dth:         return ["Tata Play", "Airtel DTH", "Sun Direct", "Dish TV", "Videocon D2H"]
        case .gas:         return ["Indane Gas", "HP Gas", "Bharat Gas", "IGL", "MGL"]
        case .water:       return ["BWSSB", "MCGM", "DJB", "Chennai Metro Water"]
        case .broadband:   return ["Airtel Fiber", "JioFiber", "ACT Fibernet", "BSNL Broadband"]
        case .postpaid:    return ["Airtel", "Jio", "Vi", "BSNL", "MTNL"]
        case .insurance:   return ["LIC", "HDFC Life", "Max Life", "SBI Life", "ICICI Lombard"]
        case .creditCard:  return ["HDFC CC", "ICICI CC", "SBI CC", "Axis CC", "Kotak CC"]
        }
    }
}
