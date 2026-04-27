//
//  PaymentTabView.swift
//  ReferenceiOSProject
//
//  Created by Ajay Girolkar on 14/04/26.
//

import SwiftUI

struct PaymentTabView: View {
    @State private var showPaymentSheet = false
    @State private var selectedAmount: Double = 1299.00
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    headerSection
                    
                    quickAmountSelector
                    
                    customAmountInput
                    
                    featuresSection
                    
                    makePaymentButton
                }
                .padding()
            }
            .navigationTitle("Payments")
            .background(Color(.systemGroupedBackground))
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }
                }
            }
            .sheet(isPresented: $showPaymentSheet) {
                FinPaymentView(amount: selectedAmount, currency: "INR")
            }
        }
    }
    
    // MARK: - Header Section
    
    private var headerSection: some View {
        VStack(spacing: 12) {
            Image(systemName: "creditcard.circle.fill")
                .font(.system(size: 60))
                .foregroundColor(.blue)
            
            Text("Secure Payment Gateway")
                .font(.title2)
                .fontWeight(.bold)
            
            Text("Multiple payment methods available")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
    }
    
    // MARK: - Quick Amount Selector
    
    private var quickAmountSelector: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Quick Select Amount")
                .font(.headline)
            
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 12) {
                ForEach([499.0, 999.0, 1299.0, 1999.0, 2999.0, 4999.0], id: \.self) { amount in
                    QuickAmountButton(
                        amount: amount,
                        isSelected: selectedAmount == amount,
                        onSelect: {
                            selectedAmount = amount
                        }
                    )
                }
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
    }
    
    // MARK: - Custom Amount Input
    
    private var customAmountInput: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Or Enter Custom Amount")
                .font(.headline)
            
            HStack {
                Text("₹")
                    .font(.title3)
                    .foregroundColor(.secondary)
                
                TextField("Enter amount", value: $selectedAmount, format: .number)
                    .keyboardType(.decimalPad)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
    }
    
    // MARK: - Features Section
    
    private var featuresSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Payment Methods")
                .font(.headline)

            FeatureRow(icon: "creditcard.fill", title: "Cards", description: "Credit & Debit Cards", color: .blue)
            FeatureRow(icon: "arrow.up.right.square.fill", title: "UPI", description: "PhonePe, Google Pay & more", color: .green)
            FeatureRow(icon: "building.columns.fill", title: "Net Banking", description: "All major banks supported", color: .orange)
            FeatureRow(icon: "wallet.pass.fill", title: "Wallets", description: "Digital wallets", color: .purple)
            FeatureRow(icon: "arrow.left.arrow.right.square.fill", title: "Bank Transfer", description: "NEFT/IMPS via IFSC", color: .teal)
            FeatureRow(icon: "doc.text.fill", title: "Bill Payment", description: "Electricity, DTH, Gas & more", color: .red)
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
    }
    
    // MARK: - Make Payment Button
    
    private var makePaymentButton: some View {
        Button {
            showPaymentSheet = true
        } label: {
            HStack {
                Image(systemName: "lock.shield.fill")
                Text("Proceed to Pay ₹\(String(format: "%.2f", selectedAmount))")
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(12)
        }
    }
}

// MARK: - Quick Amount Button

struct QuickAmountButton: View {
    let amount: Double
    let isSelected: Bool
    let onSelect: () -> Void
    
    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: 4) {
                Text("₹\(Int(amount))")
                    .font(.headline)
                    .foregroundColor(isSelected ? .white : .primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(isSelected ? Color.blue : Color(.systemGray6))
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
            )
        }
    }
}

// MARK: - Feature Row

struct FeatureRow: View {
    let icon: String
    let title: String
    let description: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(color)
                .frame(width: 40, height: 40)
                .background(color.opacity(0.1))
                .cornerRadius(8)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
        }
    }
}

#Preview {
    PaymentTabView()
}
