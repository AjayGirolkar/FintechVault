//
//  PaymentViewModel.swift
//  ReferenceiOSProject
//
//  Created for FinTrackPro Payment Module
//

import SwiftUI
internal import Combine

@MainActor
final class PaymentViewModel: ObservableObject {
    // MARK: - Published Properties
    
    @Published var selectedPaymentMethod: PaymentMethodType = .card
    @Published var selectedCardType: CardType = .credit
    @Published var selectedUPIApp: UPIApp?
    @Published var selectedBank: BankName?
    @Published var selectedWallet: WalletProvider?
    
    // Card Details
    @Published var cardNumber: String = ""
    @Published var cardHolderName: String = ""
    @Published var expiryMonth: String = ""
    @Published var expiryYear: String = ""
    @Published var cvv: String = ""
    
    // UPI Details
    @Published var upiId: String = ""
    
    // Payment State
    @Published var isProcessing = false
    @Published var paymentStatus: PaymentStatus?
    @Published var errorMessage: String?
    @Published var showSuccessScreen = false
    @Published var currentOrderId: String?
    @Published var currentPaymentId: String?
    @Published var currentReceipt: PaymentReceipt?
    
    // Amount
    let amount: Double
    let currency: String
    
    // Saved Cards
    @Published var savedCards: [SavedCard] = []
    @Published var selectedSavedCard: SavedCard?
    @Published var showAddNewCard = false
    
    // MARK: - Dependencies
    
    private let paymentService: PaymentGatewayProtocol
    
    // MARK: - Initialization
    
    init(amount: Double, 
         currency: String = "INR",
         paymentService: PaymentGatewayProtocol = RazorpayService()) {
        self.amount = amount
        self.currency = currency
        self.paymentService = paymentService
        loadSavedCards()
        
        // Print configuration info in debug mode
        #if DEBUG
        print(PaymentConfiguration.debugInfo)
        #endif
    }
    
    // MARK: - Computed Properties
    
    var formattedAmount: String {
        if currency == "INR" {
            return "₹\(String(format: "%.2f", amount))"
        } else {
            return "$\(String(format: "%.2f", amount))"
        }
    }
    
    var isCardFormValid: Bool {
        if selectedSavedCard != nil {
            return true
        }
        
        return !cardNumber.isEmpty &&
               cardNumber.count == 16 &&
               !cardHolderName.isEmpty &&
               !expiryMonth.isEmpty &&
               !expiryYear.isEmpty &&
               !cvv.isEmpty &&
               cvv.count == 3
    }
    
    var isUPIFormValid: Bool {
        return !upiId.isEmpty && upiId.contains("@")
    }
    
    var isNetBankingFormValid: Bool {
        return selectedBank != nil
    }
    
    var isWalletFormValid: Bool {
        return selectedWallet != nil
    }
    
    var canProceedWithPayment: Bool {
        switch selectedPaymentMethod {
        case .card:
            return isCardFormValid
        case .upi:
            return selectedUPIApp != nil || isUPIFormValid
        case .netBanking:
            return isNetBankingFormValid
        case .wallet:
            return isWalletFormValid
        }
    }
    
    // MARK: - Methods
    
    func loadSavedCards() {
        savedCards = [
            SavedCard(
                type: .credit,
                lastFourDigits: "4242",
                cardHolderName: "John Doe",
                expiryMonth: "12",
                expiryYear: "25",
                bankName: "HDFC Bank"
            ),
            SavedCard(
                type: .debit,
                lastFourDigits: "5678",
                cardHolderName: "John Doe",
                expiryMonth: "08",
                expiryYear: "26",
                bankName: "ICICI Bank"
            )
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
            // Step 1: Create order
            let receipt = "receipt_\(UUID().uuidString.prefix(10))"
            let order = try await paymentService.createOrder(
                amount: amount,
                currency: currency,
                receipt: receipt
            )
            
            currentOrderId = order.id
            
            print("✅ Order created: \(order.id)")
            
            // Step 2: Prepare payment details
            let paymentDetails = preparePaymentDetails()
            
            // Step 3: Process payment
            let result = try await paymentService.processPayment(
                order: order,
                paymentMethod: selectedPaymentMethod,
                paymentDetails: paymentDetails
            )
            
            currentPaymentId = result.paymentId
            
            // Step 4: Verify payment if successful
            if result.isSuccess, 
               let paymentId = result.paymentId,
               let signature = result.signature {
                
                let verified = try await paymentService.verifyPayment(
                    orderId: order.id,
                    paymentId: paymentId,
                    signature: signature
                )
                
                if verified {
                    paymentStatus = .succeeded
                    currentReceipt = buildReceipt(
                        paymentId: paymentId,
                        orderId: order.id
                    )
                    showSuccessScreen = true
                    print("✅ Payment verified successfully")
                } else {
                    paymentStatus = .failed
                    errorMessage = "Payment verification failed"
                    print("❌ Payment verification failed")
                }
            } else {
                paymentStatus = .failed
                errorMessage = result.errorMessage ?? "Payment failed"
                print("❌ Payment failed: \(result.errorMessage ?? "Unknown error")")
            }
            
        } catch let error as PaymentGatewayError {
            paymentStatus = .failed
            errorMessage = error.errorDescription
            print("❌ Payment error: \(error.errorDescription ?? "Unknown error")")
        } catch {
            paymentStatus = .failed
            errorMessage = "An unexpected error occurred: \(error.localizedDescription)"
            print("❌ Unexpected error: \(error.localizedDescription)")
        }
        
        isProcessing = false
    }
    
    private func preparePaymentDetails() -> PaymentDetails {
        var details = PaymentDetails()
        
        // Add payment method specific details
        switch selectedPaymentMethod {
        case .card:
            if let savedCard = selectedSavedCard {
                // Use saved card
                details.cardHolderName = savedCard.cardHolderName
                details.cardNumber = savedCard.lastFourDigits
            } else {
                // Use manually entered card
                details.cardNumber = cardNumber.replacingOccurrences(of: " ", with: "")
                details.cardHolderName = cardHolderName
                details.expiryMonth = expiryMonth
                details.expiryYear = expiryYear
                details.cvv = cvv
            }
            
        case .upi:
            if let upiApp = selectedUPIApp {
                details.upiApp = upiApp
            }
            if !upiId.isEmpty {
                details.upiId = upiId
            }
            
        case .netBanking:
            if let bank = selectedBank {
                details.bankCode = getBankCode(for: bank)
            }
            
        case .wallet:
            if let wallet = selectedWallet {
                details.walletProvider = getWalletCode(for: wallet)
            }
        }
        
        // Add customer details (you can get these from user profile)
        details.customerEmail = "user@example.com" // TODO: Get from user profile
        details.customerPhone = "+919876543210" // TODO: Get from user profile
        details.customerName = cardHolderName.isEmpty ? "Customer" : cardHolderName
        
        return details
    }
    
    private func getBankCode(for bank: BankName) -> String {
        switch bank {
        case .sbi: return "SBIN"
        case .hdfc: return "HDFC"
        case .icici: return "ICIC"
        case .axis: return "UTIB"
        case .kotak: return "KKBK"
        case .pnb: return "PUNB"
        case .bob: return "BARB"
        case .canara: return "CNRB"
        case .yes: return "YESB"
        case .idfc: return "IDFB"
        case .other: return "OTHER"
        }
    }
    
    private func getWalletCode(for wallet: WalletProvider) -> String {
        switch wallet {
        case .paytm: return "paytm"
        case .phonePe: return "phonepe"
        case .amazonPay: return "amazonpay"
        case .mobikwik: return "mobikwik"
        case .freecharge: return "freecharge"
        case .other: return "other"
        }
    }
    
    func resetPayment() {
        isProcessing = false
        paymentStatus = nil
        errorMessage = nil
        showSuccessScreen = false
        currentReceipt = nil
    }

    private func buildReceipt(paymentId: String, orderId: String) -> PaymentReceipt {
        let kind: PaymentReceipt.Kind = {
            switch selectedPaymentMethod {
            case .upi:        return .upiSend
            case .netBanking: return .bankTransfer
            case .card, .wallet: return .billPayment
            }
        }()

        let counterparty: String = {
            switch selectedPaymentMethod {
            case .card:       return cardHolderName.isEmpty ? "Card Payment" : cardHolderName
            case .upi:        return upiId.isEmpty ? (selectedUPIApp?.rawValue ?? "UPI") : upiId
            case .netBanking: return selectedBank?.rawValue ?? "Net Banking"
            case .wallet:     return selectedWallet?.rawValue ?? "Wallet"
            }
        }()

        let suffix: String = {
            switch selectedPaymentMethod {
            case .card:
                let digits = cardNumber.filter { $0.isNumber }
                return digits.count >= 4 ? String(digits.suffix(4)) : "••••"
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
    
    func formatCardNumber(_ input: String) -> String {
        let digits = input.filter { $0.isNumber }
        let limited = String(digits.prefix(16))
        
        var formatted = ""
        for (index, character) in limited.enumerated() {
            if index > 0 && index % 4 == 0 {
                formatted += " "
            }
            formatted.append(character)
        }
        return formatted
    }
    
    func formatExpiryDate(_ input: String) -> String {
        let digits = input.filter { $0.isNumber }
        let limited = String(digits.prefix(4))
        
        if limited.count >= 2 {
            let month = String(limited.prefix(2))
            let year = String(limited.dropFirst(2))
            return year.isEmpty ? month : "\(month)/\(year)"
        }
        return limited
    }
}
