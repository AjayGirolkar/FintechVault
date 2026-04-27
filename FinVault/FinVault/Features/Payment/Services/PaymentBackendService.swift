//
//  PaymentBackendService.swift
//  ReferenceiOSProject
//
//  Backend API service for payment operations
//

import Foundation
import os

// MARK: - Payment Backend Service

class PaymentBackendService {

    private static let logger = Logger(subsystem: "com.ajaygirolkar.fintechvault", category: "payment")

    private let baseURL: String
    private let session: URLSession
    
    // MARK: - Initialization
    
    init(baseURL: String = PaymentConfiguration.Backend.baseURL) {
        self.baseURL = baseURL
        
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = PaymentConfiguration.Backend.timeout
        self.session = URLSession(configuration: configuration)
    }
    
    // MARK: - Public Methods
    
    /// Create payment order on backend
    func createOrder(amount: Double, currency: String, receipt: String) async throws -> PaymentOrder {
        
        // If backend is not configured, create a mock order
        guard PaymentConfiguration.Backend.isEnabled else {
            return createMockOrder(amount: amount, currency: currency, receipt: receipt)
        }
        
        let endpoint = "\(baseURL)/api/payments/create-order"
        guard let url = URL(string: endpoint) else {
            throw PaymentGatewayError.invalidConfiguration
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: Any] = [
            "amount": amount,
            "currency": currency,
            "receipt": receipt
        ]
        
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        do {
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw PaymentGatewayError.networkError(URLError(.badServerResponse))
            }
            
            guard (200...299).contains(httpResponse.statusCode) else {
                let errorMessage = String(data: data, encoding: .utf8) ?? "Unknown error"
                throw PaymentGatewayError.orderCreationFailed("HTTP \(httpResponse.statusCode): \(errorMessage)")
            }
            
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            let order = try decoder.decode(PaymentOrder.self, from: data)
            return order
            
        } catch let error as PaymentGatewayError {
            throw error
        } catch {
            throw PaymentGatewayError.networkError(error)
        }
    }
    
    /// Verify payment signature on backend
    func verifyPayment(orderId: String, paymentId: String, signature: String) async throws -> Bool {
        
        guard PaymentConfiguration.Backend.isEnabled else {
            Self.logger.debug("Backend disabled — simulating verification")
            try await Task.sleep(nanoseconds: 1_000_000_000)
            return true
        }
        
        let endpoint = "\(baseURL)/api/payments/verify"
        guard let url = URL(string: endpoint) else {
            throw PaymentGatewayError.invalidConfiguration
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: String] = [
            "razorpay_order_id": orderId,
            "razorpay_payment_id": paymentId,
            "razorpay_signature": signature
        ]
        
        request.httpBody = try JSONEncoder().encode(body)
        
        do {
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw PaymentGatewayError.networkError(URLError(.badServerResponse))
            }
            
            guard (200...299).contains(httpResponse.statusCode) else {
                let errorMessage = String(data: data, encoding: .utf8) ?? "Unknown error"
                throw PaymentGatewayError.verificationFailed("HTTP \(httpResponse.statusCode): \(errorMessage)")
            }
            
            let result = try JSONDecoder().decode(VerificationResponse.self, from: data)
            return result.success
            
        } catch let error as PaymentGatewayError {
            throw error
        } catch {
            throw PaymentGatewayError.networkError(error)
        }
    }
    
    /// Get payment status from backend
    func getPaymentStatus(paymentId: String) async throws -> PaymentStatus {
        
        guard PaymentConfiguration.Backend.isEnabled else {
            Self.logger.debug("Backend disabled — returning mock status")
            try await Task.sleep(nanoseconds: 500_000_000)
            return .succeeded
        }
        
        let endpoint = "\(baseURL)/api/payments/status/\(paymentId)"
        guard let url = URL(string: endpoint) else {
            throw PaymentGatewayError.invalidConfiguration
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        
        do {
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw PaymentGatewayError.networkError(URLError(.badServerResponse))
            }
            
            guard (200...299).contains(httpResponse.statusCode) else {
                throw PaymentGatewayError.networkError(URLError(.badServerResponse))
            }
            
            let statusResponse = try JSONDecoder().decode(StatusResponse.self, from: data)
            return statusResponse.status
            
        } catch let error as PaymentGatewayError {
            throw error
        } catch {
            throw PaymentGatewayError.networkError(error)
        }
    }
    
    // MARK: - Private Methods
    
    /// Create a mock order for testing
    private func createMockOrder(amount: Double, currency: String, receipt: String) -> PaymentOrder {
        Self.logger.debug("Creating mock order")
        return PaymentOrder(
            id: "order_test_\(UUID().uuidString.prefix(14))",
            amount: amount,
            currency: currency,
            receipt: receipt,
            status: "created",
            createdAt: Date()
        )
    }
}

// MARK: - Response Models

private struct VerificationResponse: Codable {
    let success: Bool
    let message: String?
}

private struct StatusResponse: Codable {
    let status: PaymentStatus
    let paymentId: String
    let orderId: String
}
