//
//  FinPaymentView.swift
//  ReferenceiOSProject
//
//  Created for FinTrackPro Payment Module
//

import SwiftUI

struct FinPaymentView: View {
    @State private var viewModel: PaymentViewModel
    @Environment(\.dismiss) private var dismiss

    init(amount: Double, currency: String = "INR") {
        _viewModel = State(wrappedValue: PaymentViewModel(amount: amount, currency: currency))
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                if viewModel.showSuccessScreen, let receipt = viewModel.currentReceipt {
                    PaymentSuccessView(
                        receipt: receipt,
                        onDone: { dismiss() }
                    )
                } else {
                    mainContent
                }
            }
            .navigationTitle("Payment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private var mainContent: some View {
        ScrollView {
            VStack(spacing: 20) {
                amountSection
                paymentMethodSelector
                paymentDetailsSection

                Spacer(minLength: 20)

                if let error = viewModel.errorMessage {
                    errorBanner(error)
                }

                payButton
            }
            .padding()
        }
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
    }
    
    // MARK: - Amount Section
    
    private var amountSection: some View {
        VStack(spacing: 8) {
            Text("Amount to Pay")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Text(viewModel.formattedAmount)
                .font(.system(size: 36, weight: .bold))
                .foregroundColor(.primary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.05), radius: 8, y: 4)
    }
    
    // MARK: - Payment Method Selector
    
    private var paymentMethodSelector: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Select Payment Method")
                    .font(.headline)
                Spacer()
            }
            
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(PaymentMethodType.allCases) { method in
                    PaymentMethodButton(
                        method: method,
                        isSelected: viewModel.selectedPaymentMethod == method,
                        action: {
                            withAnimation(.spring(response: 0.3)) {
                                viewModel.selectPaymentMethod(method)
                            }
                        }
                    )
                }
            }
        }
    }
    
    // MARK: - Payment Details Section
    
    @ViewBuilder
    private var paymentDetailsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch viewModel.selectedPaymentMethod {
            case .card:
                CardPaymentView(viewModel: viewModel)
            case .upi:
                UPIPaymentView(viewModel: viewModel)
            case .netBanking:
                NetBankingPaymentView(viewModel: viewModel)
            case .wallet:
                WalletPaymentView(viewModel: viewModel)
            case .bankTransfer:
                BankTransferPaymentView(viewModel: viewModel)
            case .billPayment:
                BillerPickerView(viewModel: viewModel)
            }
        }
    }
    
    // MARK: - Pay Button
    
    private var payButton: some View {
        Button {
            Task {
                await viewModel.processPayment()
            }
        } label: {
            HStack {
                if viewModel.isProcessing {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                } else {
                    Text("Pay \(viewModel.formattedAmount)")
                        .fontWeight(.semibold)
                }
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(viewModel.canProceedWithPayment && !viewModel.isProcessing ? Color.blue : Color.gray)
            .foregroundColor(.white)
            .cornerRadius(12)
        }
        .disabled(!viewModel.canProceedWithPayment || viewModel.isProcessing)
    }
    
    // MARK: - Error Banner
    
    private func errorBanner(_ message: String) -> some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(.red)
            Text(message)
                .font(.subheadline)
                .foregroundColor(.red)
            Spacer()
        }
        .padding()
        .background(Color.red.opacity(0.1))
        .cornerRadius(8)
    }
}

// MARK: - Payment Method Button

struct PaymentMethodButton: View {
    let method: PaymentMethodType
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 12) {
                Image(systemName: method.icon)
                    .font(.title2)
                    .foregroundColor(isSelected ? .white : method.color)
                
                Text(method.rawValue)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(isSelected ? .white : .primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .background(isSelected ? method.color : Color(.systemBackground))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? method.color : Color.clear, lineWidth: 2)
            )
            .shadow(color: isSelected ? method.color.opacity(0.3) : .black.opacity(0.05), radius: 8, y: 4)
        }
    }
}

// MARK: - Preview

#Preview {
    FinPaymentView(amount: 1299.00)
}
