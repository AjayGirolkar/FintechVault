//
//  RazorpayManager.swift
//  ReferenceiOSProject
//
//  Razorpay SDK Manager
//  Handles Razorpay checkout UI and payment processing
//

import Foundation
import UIKit
import os

import Razorpay
import RazorpayCore

// MARK: - Razorpay Manager

/// Manages Razorpay SDK integration and payment processing
/// Note: Requires Razorpay SDK to be installed
/// Add package: https://github.com/razorpay/razorpay-pod
@MainActor
class RazorpayManager: NSObject {

    static let shared = RazorpayManager()

    private static let logger = Logger(subsystem: "com.ajaygirolkar.fintechvault", category: "payment")

    private var razorpay: RazorpayCheckout?
    private var paymentCompletion: ((Result<RazorpayPaymentResult, Error>) -> Void)?
    private var currentOrderId: String?
    
    // MARK: - Initialization
    
    private override init() {
        super.init()
        setupRazorpay()
    }
    
    // MARK: - Setup
    
    private func setupRazorpay() {
        let keyId = PaymentConfiguration.Razorpay.keyId
        guard !keyId.isEmpty && !keyId.contains("YOUR_KEY_HERE") else {
            Self.logger.warning("Razorpay key not configured — set RAZORPAY_KEY_ID in Secrets.xcconfig")
            return
        }
        razorpay = RazorpayCheckout.initWithKey(keyId, andDelegate: self)
        Self.logger.info("Razorpay SDK initialized with key: \(keyId.prefix(12))...")
    }
    
    // MARK: - Public Methods
    
    /// Process payment with Razorpay SDK
    func processPayment(
        order: PaymentOrder,
        paymentDetails: PaymentDetails,
        completion: @escaping (Result<RazorpayPaymentResult, Error>) -> Void
    ) {
        guard let razorpay = razorpay else {
            completion(.failure(RazorpayError.sdkNotInitialized))
            return
        }
        
        self.paymentCompletion = completion
        self.currentOrderId = order.id
        
        // Prepare options
        var options: [String: Any] = [
            "key": PaymentConfiguration.Razorpay.keyId,
            "amount": Int(order.amount * 100), // Convert to paise
            "currency": order.currency,
            "name": PaymentConfiguration.Razorpay.companyName,
            "theme": ["color": PaymentConfiguration.Razorpay.themeColor]
        ]

        // Only include order_id when it's a real Razorpay order (not a mock/dev order)
        if !order.id.hasPrefix("order_test_") {
            options["order_id"] = order.id
        }

        // Add company logo if available
        if let logo = PaymentConfiguration.Razorpay.companyLogo {
            options["image"] = logo
        }

        // Add receipt if available
        if let receipt = order.receipt {
            options["receipt"] = receipt
        }
        
        // Add customer details (prefill)
        var prefill: [String: String] = [:]
        if let email = paymentDetails.customerEmail {
            prefill["email"] = email
        }
        if let phone = paymentDetails.customerPhone {
            prefill["contact"] = phone
        }
        if let name = paymentDetails.customerName {
            prefill["name"] = name
        }
        if !prefill.isEmpty {
            options["prefill"] = prefill
        }
        
        // Payment method specific options
        if let upiId = paymentDetails.upiId {
            options["method"] = "upi"
            options["vpa"] = upiId
        } else if let bankCode = paymentDetails.bankCode {
            options["method"] = "netbanking"
            options["bank"] = bankCode
        } else if let wallet = paymentDetails.walletProvider {
            options["method"] = "wallet"
            options["wallet"] = wallet
        }
        
        Self.logger.info("Launching Razorpay checkout for order: \(order.id, privacy: .private)")
        razorpay.open(options)
    }
    
    /// Check if Razorpay SDK is available and configured
    nonisolated static var isAvailable: Bool {
        let keyId = PaymentConfiguration.Razorpay.keyId
        return !keyId.isEmpty && !keyId.contains("YOUR_KEY_HERE")
    }
}

// MARK: - Razorpay Delegate

extension RazorpayManager: RazorpayPaymentCompletionProtocol {
    
    func onPaymentSuccess(_ payment_id: String) {
        onPaymentSuccess(payment_id, andData: [:])
    }
    
    func onPaymentSuccess(_ payment_id: String, andData response: [AnyHashable: Any]) {
        RazorpayManager.logger.info("Razorpay payment success: \(payment_id, privacy: .private)")
        
        // Extract signature if available
        let signature = response["razorpay_signature"] as? String
        let orderId = response["razorpay_order_id"] as? String ?? currentOrderId ?? ""
        
        let result = RazorpayPaymentResult(
            paymentId: payment_id,
            orderId: orderId,
            signature: signature,
            response: response as [AnyHashable: Any]
        )
        
        paymentCompletion?(.success(result))
        paymentCompletion = nil
        currentOrderId = nil
    }
    
    func onPaymentError(_ code: Int32, description: String) {
        onPaymentError(code, description: description, andData: [:])
    }
    
    func onPaymentError(_ code: Int32, description: String, andData response: [AnyHashable: Any]) {
        RazorpayManager.logger.error("Razorpay error \(code): \(description, privacy: .public)")
        
        let error = RazorpayError.paymentFailed(code: Int(code), message: description)
        paymentCompletion?(.failure(error))
        paymentCompletion = nil
        currentOrderId = nil
    }
}

// MARK: - Razorpay Payment Result

struct RazorpayPaymentResult {
    let paymentId: String
    let orderId: String
    let signature: String?
    let response: [AnyHashable: Any]?
}

// MARK: - Razorpay Error

enum RazorpayError: LocalizedError {
    case sdkNotInstalled
    case sdkNotInitialized
    case sdkNotLinked
    case paymentFailed(code: Int, message: String)
    case userCancelled
    
    var errorDescription: String? {
        switch self {
        case .sdkNotInstalled:
            return "Razorpay SDK is not installed. Please add it via Swift Package Manager."
        case .sdkNotInitialized:
            return "Razorpay SDK is not properly initialized. Check your API key configuration."
        case .sdkNotLinked:
            return "Razorpay SDK not linked to target. Follow steps in FIX_RAZORPAY_SDK.md to link RazorpayCheckout framework."
        case .paymentFailed(let code, let message):
            return "Payment failed (Code: \(code)): \(message)"
        case .userCancelled:
            return "Payment cancelled by user"
        }
    }
}
