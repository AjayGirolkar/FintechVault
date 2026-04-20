//
//  PaymentConfiguration.swift
//  ReferenceiOSProject
//
//  Payment Gateway Configuration
//

import Foundation

// MARK: - Payment Configuration

struct PaymentConfiguration {
    
    // MARK: - Razorpay Configuration
    
    struct Razorpay {
        // TODO: Replace with your actual Razorpay keys
        // Get keys from: https://dashboard.razorpay.com/app/keys
        
        /// Razorpay Key ID (Public key - safe to store in app)
        /// Test Mode: Starts with "rzp_test_"
        /// Live Mode: Starts with "rzp_live_"
        static var keyId: String {
            // You can add your test key here, or load from environment
            #if DEBUG
            return ProcessInfo.processInfo.environment["RAZORPAY_KEY_ID"] ?? "rzp_test_YOUR_KEY_HERE"
            #else
            return ProcessInfo.processInfo.environment["RAZORPAY_KEY_ID"] ?? "rzp_live_YOUR_KEY_HERE"
            #endif
        }
        
        /// Company/App name shown in Razorpay checkout
        static let companyName = "FinTrackPro"
        
        /// Company logo URL (optional)
        static let companyLogo: String? = nil
        
        /// Theme color for Razorpay checkout (hex format)
        static let themeColor = "#3399cc"
        
        /// Enable/disable Razorpay integration
        static var isEnabled: Bool {
            return !keyId.contains("YOUR_KEY_HERE")
        }
    }
    
    // MARK: - Backend Configuration
    
    struct Backend {
        /// Your backend base URL
        /// This should point to your server that creates orders and verifies payments
        static var baseURL: String {
            #if DEBUG
            return ProcessInfo.processInfo.environment["BACKEND_URL"] ?? "http://localhost:3000"
            #else
            return ProcessInfo.processInfo.environment["BACKEND_URL"] ?? "https://your-api.com"
            #endif
        }
        
        /// Timeout for network requests (in seconds)
        static let timeout: TimeInterval = 30
        
        /// Enable/disable backend integration
        static var isEnabled: Bool {
            return !baseURL.contains("your-api.com") && !baseURL.contains("localhost")
        }
    }
    
    // MARK: - App Configuration
    
    /// Supported currencies
    static let supportedCurrencies = ["INR", "USD", "EUR", "GBP"]
    
    /// Default currency
    static let defaultCurrency = "INR"
    
    /// Minimum payment amount
    static let minimumAmount: Double = 1.0
    
    /// Maximum payment amount
    static let maximumAmount: Double = 100000.0
    
    /// Enable test mode (uses simulated payments)
    static var isTestMode: Bool {
        #if DEBUG
        return !Razorpay.isEnabled || !Backend.isEnabled
        #else
        return false
        #endif
    }
    
    // MARK: - Validation
    
    static func validate() throws {
        guard supportedCurrencies.contains(defaultCurrency) else {
            throw PaymentGatewayError.invalidConfiguration
        }
        
        guard minimumAmount > 0 && maximumAmount > minimumAmount else {
            throw PaymentGatewayError.invalidConfiguration
        }
    }
}

// MARK: - Configuration Extension

extension PaymentConfiguration {
    
    /// Get configuration info for debugging
    static var debugInfo: String {
        """
        Payment Configuration:
        - Razorpay Enabled: \(Razorpay.isEnabled)
        - Razorpay Key: \(Razorpay.keyId.prefix(15))...
        - Backend Enabled: \(Backend.isEnabled)
        - Backend URL: \(Backend.baseURL)
        - Test Mode: \(isTestMode)
        - Default Currency: \(defaultCurrency)
        """
    }
}
