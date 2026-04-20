//
//  RazorpayService.swift
//  ReferenceiOSProject
//
//  Razorpay Payment Gateway Service
//

import Foundation
import UIKit

// MARK: - Razorpay Service

/// Razorpay payment gateway implementation
/// Note: Requires Razorpay SDK to be installed via Swift Package Manager
/// Add package: https://github.com/razorpay/razorpay-pod
class RazorpayService: PaymentGatewayProtocol {
    
    // MARK: - Properties
    
    private let keyId: String
    private let backendService: PaymentBackendService
    
    // MARK: - Initialization
    
    init(keyId: String = PaymentConfiguration.Razorpay.keyId,
         backendService: PaymentBackendService = PaymentBackendService()) {
        self.keyId = keyId
        self.backendService = backendService
    }
    
    // MARK: - PaymentGatewayProtocol
    
    func createOrder(amount: Double, currency: String, receipt: String) async throws -> PaymentOrder {
        // Validate amount
        guard amount >= PaymentConfiguration.minimumAmount else {
            throw PaymentGatewayError.invalidAmount
        }
        
        guard amount <= PaymentConfiguration.maximumAmount else {
            throw PaymentGatewayError.invalidAmount
        }
        
        // Validate currency
        guard PaymentConfiguration.supportedCurrencies.contains(currency) else {
            throw PaymentGatewayError.invalidCurrency
        }
        
        // Create order via backend
        do {
            let order = try await backendService.createOrder(
                amount: amount,
                currency: currency,
                receipt: receipt
            )
            return order
        } catch {
            throw PaymentGatewayError.orderCreationFailed(error.localizedDescription)
        }
    }
    
    func processPayment(
        order: PaymentOrder,
        paymentMethod: PaymentMethodType,
        paymentDetails: PaymentDetails
    ) async throws -> PaymentResult {
        
        // Check if test mode
//        if PaymentConfiguration.isTestMode {
//            return try await simulatePayment(order: order, paymentMethod: paymentMethod)
//        }
        
        // Process real payment with Razorpay SDK
        // This will be implemented when Razorpay SDK is added
        return try await processRazorpayPayment(
            order: order,
            paymentMethod: paymentMethod,
            paymentDetails: paymentDetails
        )
    }
    
    func verifyPayment(orderId: String, paymentId: String, signature: String) async throws -> Bool {
        do {
            return try await backendService.verifyPayment(
                orderId: orderId,
                paymentId: paymentId,
                signature: signature
            )
        } catch {
            throw PaymentGatewayError.verificationFailed(error.localizedDescription)
        }
    }
    
    func getPaymentStatus(paymentId: String) async throws -> PaymentStatus {
        return try await backendService.getPaymentStatus(paymentId: paymentId)
    }
    
    // MARK: - Private Methods
    
    /// Process payment with Razorpay SDK
    private func processRazorpayPayment(
        order: PaymentOrder,
        paymentMethod: PaymentMethodType,
        paymentDetails: PaymentDetails
    ) async throws -> PaymentResult {
        
        // Check if Razorpay SDK is available and configured
        guard RazorpayManager.isAvailable else {
            print("⚠️ Razorpay SDK not available. Using test mode.")
            return try await simulatePayment(order: order, paymentMethod: paymentMethod)
        }
        
        // Use actual Razorpay SDK
        return try await withCheckedThrowingContinuation { continuation in
            Task { @MainActor in
                RazorpayManager.shared.processPayment(
                    order: order,
                    paymentDetails: paymentDetails
                ) { result in
                    switch result {
                    case .success(let razorpayResult):
                        // Payment successful - create result
                        let paymentResult = PaymentResult(
                            success: true,
                            transactionId: razorpayResult.paymentId,
                            orderId: razorpayResult.orderId,
                            paymentId: razorpayResult.paymentId,
                            status: .succeeded,
                            errorMessage: nil,
                            signature: razorpayResult.signature
                        )
                        continuation.resume(returning: paymentResult)
                        
                    case .failure(let error):
                        // Payment failed
                        let paymentResult = PaymentResult(
                            success: false,
                            transactionId: nil,
                            orderId: order.id,
                            paymentId: nil,
                            status: .failed,
                            errorMessage: error.localizedDescription,
                            signature: nil
                        )
                        continuation.resume(returning: paymentResult)
                    }
                }
            }
        }
    }
    
    /// Simulate payment for testing without backend
    private func simulatePayment(
        order: PaymentOrder,
        paymentMethod: PaymentMethodType
    ) async throws -> PaymentResult {
        
        print("🧪 Test Mode: Simulating payment...")
        print("   Order ID: \(order.id)")
        print("   Amount: \(order.currency) \(order.amount)")
        print("   Method: \(paymentMethod.rawValue)")
        
        // Simulate network delay
        try await Task.sleep(nanoseconds: 2_000_000_000) // 2 seconds
        
        // Simulate 90% success rate
        let success = Int.random(in: 1...100) <= 90
        
        if success {
            let paymentId = "pay_test_\(UUID().uuidString.prefix(14))"
            return PaymentResult(
                success: true,
                transactionId: UUID().uuidString,
                orderId: order.id,
                paymentId: paymentId,
                status: .succeeded,
                errorMessage: nil,
                signature: "test_signature_\(UUID().uuidString.prefix(10))"
            )
        } else {
            return PaymentResult(
                success: false,
                transactionId: nil,
                orderId: order.id,
                paymentId: nil,
                status: .failed,
                errorMessage: "Simulated payment failure for testing",
                signature: nil
            )
        }
    }
}
