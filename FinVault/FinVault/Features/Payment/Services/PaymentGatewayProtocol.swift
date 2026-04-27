//
//  PaymentGatewayProtocol.swift
//  ReferenceiOSProject
//
//  Payment Gateway Service Protocol
//

import Foundation

// MARK: - Payment Gateway Protocol

/// Protocol defining payment gateway operations
protocol PaymentGatewayProtocol {
    /// Create a payment order
    func createOrder(amount: Double, currency: String, receipt: String) async throws -> PaymentOrder
    
    /// Process payment with the gateway
    func processPayment(order: PaymentOrder, paymentMethod: PaymentMethodType, paymentDetails: PaymentDetails) async throws -> PaymentResult
    
    /// Verify payment signature
    func verifyPayment(orderId: String, paymentId: String, signature: String) async throws -> Bool
    
    /// Get payment status
    func getPaymentStatus(paymentId: String) async throws -> PaymentStatus
}

// MARK: - Payment Order

struct PaymentOrder: Codable {
    let id: String
    let amount: Double
    let currency: String
    let receipt: String?
    let status: String
    let createdAt: Date?
    
    enum CodingKeys: String, CodingKey {
        case id
        case amount
        case currency
        case receipt
        case status
        case createdAt = "created_at"
    }
}

// MARK: - Payment Details

struct PaymentDetails {
    // Card
    var cardNumber: String?
    var cardHolderName: String?
    var expiryMonth: String?
    var expiryYear: String?
    var cvv: String?

    // UPI
    var upiId: String?
    var upiApp: UPIApp?

    // Net Banking
    var bankCode: String?

    // Wallet
    var walletProvider: String?

    // Bank Transfer
    var bankAccountNumber: String?
    var ifscCode: String?
    var beneficiaryName: String?

    // Bill Payment
    var billerCategory: String?
    var billerName: String?
    var billerCustomerId: String?

    // Customer
    var customerEmail: String?
    var customerPhone: String?
    var customerName: String?
}

// MARK: - Payment Result

struct PaymentResult {
    let success: Bool
    let transactionId: String?
    let orderId: String
    let paymentId: String?
    let status: PaymentStatus
    let errorMessage: String?
    let signature: String?
    
    var isSuccess: Bool {
        return success && status == .succeeded
    }
}

// MARK: - Payment Gateway Error

enum PaymentGatewayError: LocalizedError {
    case invalidConfiguration
    case invalidAmount
    case invalidCurrency
    case orderCreationFailed(String)
    case paymentProcessingFailed(String)
    case verificationFailed(String)
    case networkError(Error)
    case userCancelled
    case unknown(String)
    
    var errorDescription: String? {
        switch self {
        case .invalidConfiguration:
            return "Payment gateway is not properly configured"
        case .invalidAmount:
            return "Invalid payment amount"
        case .invalidCurrency:
            return "Invalid or unsupported currency"
        case .orderCreationFailed(let message):
            return "Failed to create order: \(message)"
        case .paymentProcessingFailed(let message):
            return "Payment processing failed: \(message)"
        case .verificationFailed(let message):
            return "Payment verification failed: \(message)"
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .userCancelled:
            return "Payment cancelled by user"
        case .unknown(let message):
            return "Unknown error: \(message)"
        }
    }
}
