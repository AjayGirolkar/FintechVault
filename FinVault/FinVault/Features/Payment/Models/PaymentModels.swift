//
//  PaymentModels.swift
//  ReferenceiOSProject
//
//  Created for FinTrackPro Payment Module
//

import SwiftUI

// MARK: - Payment Method Types


enum PaymentMethodType: String, CaseIterable, Identifiable {
    case card = "Card"
    case upi = "UPI"
    case netBanking = "Net Banking"
    case wallet = "Wallet"
    case bankTransfer = "Bank Transfer"
    case billPayment = "Bill Payment"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .card:         return "creditcard.fill"
        case .upi:          return "arrow.up.right.square.fill"
        case .netBanking:   return "building.columns.fill"
        case .wallet:       return "wallet.pass.fill"
        case .bankTransfer: return "arrow.left.arrow.right.square.fill"
        case .billPayment:  return "doc.text.fill"
        }
    }

    var color: Color {
        switch self {
        case .card:         return .blue
        case .upi:          return .green
        case .netBanking:   return .orange
        case .wallet:       return .purple
        case .bankTransfer: return .teal
        case .billPayment:  return .red
        }
    }
}

// MARK: - Card Type

enum CardType: String, CaseIterable {
    case credit = "Credit Card"
    case debit = "Debit Card"
    
    var icon: String {
        switch self {
        case .credit: return "creditcard"
        case .debit: return "creditcard.fill"
        }
    }
}

// MARK: - UPI Apps

enum UPIApp: String, CaseIterable, Identifiable {
    case phonePe = "PhonePe"
    case googlePay = "Google Pay"
    case paytm = "Paytm"
    case amazonPay = "Amazon Pay"
    case bhim = "BHIM"
    case other = "Other UPI"
    
    var id: String { rawValue }
    
    var icon: String {
        switch self {
        case .phonePe: return "circle.fill"
        case .googlePay: return "g.circle.fill"
        case .paytm: return "p.circle.fill"
        case .amazonPay: return "a.circle.fill"
        case .bhim: return "b.circle.fill"
        case .other: return "ellipsis.circle.fill"
        }
    }
    
    var color: Color {
        switch self {
        case .phonePe: return Color.purple
        case .googlePay: return Color.green
        case .paytm: return Color.blue
        case .amazonPay: return Color.orange
        case .bhim: return Color.red
        case .other: return Color.gray
        }
    }
}

// MARK: - Popular Banks

enum BankName: String, CaseIterable, Identifiable {
    case sbi = "State Bank of India"
    case hdfc = "HDFC Bank"
    case icici = "ICICI Bank"
    case axis = "Axis Bank"
    case kotak = "Kotak Mahindra Bank"
    case pnb = "Punjab National Bank"
    case bob = "Bank of Baroda"
    case canara = "Canara Bank"
    case yes = "Yes Bank"
    case idfc = "IDFC First Bank"
    case other = "Other Banks"
    
    var id: String { rawValue }
    
    var icon: String {
        return "building.columns"
    }
}

// MARK: - Wallet Providers

enum WalletProvider: String, CaseIterable, Identifiable {
    case paytm = "Paytm Wallet"
    case phonePe = "PhonePe Wallet"
    case amazonPay = "Amazon Pay"
    case mobikwik = "Mobikwik"
    case freecharge = "Freecharge"
    case other = "Other Wallet"
    
    var id: String { rawValue }
    
    var icon: String {
        return "wallet.pass.fill"
    }
}

// MARK: - Saved Card Model

struct SavedCard: Identifiable {
    let id = UUID()
    let type: CardType
    let lastFourDigits: String
    let cardHolderName: String
    let expiryMonth: String
    let expiryYear: String
    let bankName: String
    
    var displayNumber: String {
        "•••• •••• •••• \(lastFourDigits)"
    }
    
    var expiryDisplay: String {
        "\(expiryMonth)/\(expiryYear)"
    }
}

// MARK: - Payment Request

struct PaymentRequest {
    let amount: Double
    let currency: String
    let orderId: String
    let description: String
    let customerEmail: String?
    let customerPhone: String?
}

// MARK: - Payment Response

struct PaymentResponse {
    let transactionId: String
    let status: PaymentStatus
    let amount: Double
    let timestamp: Date
    let paymentMethod: PaymentMethodType
}

// MARK: - Payment Status

enum PaymentStatus: String, Codable {
    case pending = "pending"
    case processing = "processing"
    case succeeded = "succeeded"
    case failed = "failed"
    case cancelled = "cancelled"
    
    var displayName: String {
        switch self {
        case .pending: return "Pending"
        case .processing: return "Processing"
        case .succeeded: return "Succeeded"
        case .failed: return "Failed"
        case .cancelled: return "Cancelled"
        }
    }
    
    var color: Color {
        switch self {
        case .pending: return .orange
        case .processing: return .blue
        case .succeeded: return .green
        case .failed: return .red
        case .cancelled: return .gray
        }
    }
}
