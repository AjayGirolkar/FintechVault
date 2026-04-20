//
//  RazorpayManager.swift
//  ReferenceiOSProject
//
//  Razorpay SDK Manager
//  Handles Razorpay checkout UI and payment processing
//

import Foundation
import UIKit

// Conditional import - only if SDK is properly linked
#if canImport(RazorpayCheckout)
import RazorpayCheckout
#endif

// MARK: - Razorpay Manager

/// Manages Razorpay SDK integration and payment processing
/// Note: Requires Razorpay SDK to be installed
/// Add package: https://github.com/razorpay/razorpay-pod
@MainActor
class RazorpayManager: NSObject {
    
    // MARK: - Singleton
    
    static let shared = RazorpayManager()
    
    // MARK: - Properties
    
    #if canImport(RazorpayCheckout)
    private var razorpay: RazorpayCheckout?
    #endif
    
    private var paymentCompletion: ((Result<RazorpayPaymentResult, Error>) -> Void)?
    private var currentOrderId: String?
    
    // MARK: - Initialization
    
    private override init() {
        super.init()
        setupRazorpay()
    }
    
    // MARK: - Setup
    
    private func setupRazorpay() {
        #if canImport(RazorpayCheckout)
        let keyId = PaymentConfiguration.Razorpay.keyId
        guard !keyId.contains("YOUR_KEY_HERE") else {
            print("⚠️ Razorpay SDK: Key not configured. Add your key in PaymentConfiguration.swift")
            return
        }
        
        razorpay = RazorpayCheckout.initWithKey(keyId, andDelegate: self)
        print("✅ Razorpay SDK initialized with key: \(keyId.prefix(15))...")
        #else
        print("⚠️ Razorpay SDK not linked to target")
        print("   Follow steps in FIX_RAZORPAY_SDK.md to link RazorpayCheckout")
        print("   Using test mode for now...")
        #endif
    }
    
    // MARK: - Public Methods
    
    /// Process payment with Razorpay SDK
    func processPayment(
        order: PaymentOrder,
        paymentDetails: PaymentDetails,
        completion: @escaping (Result<RazorpayPaymentResult, Error>) -> Void
    ) {
        #if canImport(RazorpayCheckout)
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
            "order_id": order.id,
            "name": PaymentConfiguration.Razorpay.companyName,
            "theme": ["color": PaymentConfiguration.Razorpay.themeColor]
        ]
        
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
        
        print("🚀 Launching Razorpay checkout...")
        print("   Order ID: \(order.id)")
        print("   Amount: \(order.currency) \(order.amount)")
        
        // Launch Razorpay checkout
        razorpay.open(options)
        #else
        // SDK not linked - return error
        print("❌ Razorpay SDK not linked to target")
        print("   Follow steps in FIX_RAZORPAY_SDK.md")
        completion(.failure(RazorpayError.sdkNotLinked))
        #endif
    }
    
    /// Check if Razorpay SDK is available and configured
    nonisolated static var isAvailable: Bool {
        #if canImport(RazorpayCheckout)
        let keyId = PaymentConfiguration.Razorpay.keyId
        return !keyId.contains("YOUR_KEY_HERE")
        #else
        return false
        #endif
    }
}

// MARK: - Razorpay Delegate

#if canImport(RazorpayCheckout)
extension RazorpayManager: RazorpayPaymentCompletionProtocol {
    
    func onPaymentSuccess(_ payment_id: String, andData response: [AnyHashable: Any]?) {
        print("✅ Razorpay payment success!")
        print("   Payment ID: \(payment_id)")
        
        // Extract signature if available
        let signature = response?["razorpay_signature"] as? String
        let orderId = response?["razorpay_order_id"] as? String ?? currentOrderId ?? ""
        
        let result = RazorpayPaymentResult(
            paymentId: payment_id,
            orderId: orderId,
            signature: signature,
            response: response
        )
        
        paymentCompletion?(.success(result))
        paymentCompletion = nil
        currentOrderId = nil
    }
    
    func onPaymentError(_ code: Int32, description: String, andData response: [AnyHashable: Any]?) {
        print("❌ Razorpay payment error!")
        print("   Code: \(code)")
        print("   Description: \(description)")
        
        let error = RazorpayError.paymentFailed(code: Int(code), message: description)
        paymentCompletion?(.failure(error))
        paymentCompletion = nil
        currentOrderId = nil
    }
}
#endif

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
