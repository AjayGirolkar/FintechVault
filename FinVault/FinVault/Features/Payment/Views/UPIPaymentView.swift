//
//  UPIPaymentView.swift
//  ReferenceiOSProject
//
//  Created for FinTrackPro Payment Module
//

import SwiftUI

struct UPIPaymentView: View {
    @ObservedObject var viewModel: PaymentViewModel
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("UPI Payment")
                .font(.headline)
            
            upiAppsGrid
            
            Divider()
                .padding(.vertical, 8)
            
            upiIdInput
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
    }
    
    // MARK: - UPI Apps Grid
    
    private var upiAppsGrid: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Pay using UPI Apps")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 16) {
                ForEach(UPIApp.allCases) { app in
                    UPIAppButton(
                        app: app,
                        isSelected: viewModel.selectedUPIApp == app,
                        onSelect: {
                            withAnimation(.spring(response: 0.3)) {
                                viewModel.selectedUPIApp = app
                                viewModel.upiId = ""
                            }
                        }
                    )
                }
            }
        }
    }
    
    // MARK: - UPI ID Input
    
    private var upiIdInput: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Or enter UPI ID")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            TextField("yourname@upi", text: $viewModel.upiId)
                .textFieldStyle(RoundedBorderTextFieldStyle())
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .onChange(of: viewModel.upiId) { _, newValue in
                    if !newValue.isEmpty {
                        viewModel.selectedUPIApp = nil
                    }
                }
            
            HStack(spacing: 4) {
                Image(systemName: "info.circle.fill")
                    .font(.caption)
                    .foregroundColor(.blue)
                Text("Enter your UPI ID (e.g., yourname@paytm, yourname@okaxis)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - UPI App Button

struct UPIAppButton: View {
    let app: UPIApp
    let isSelected: Bool
    let onSelect: () -> Void
    
    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(app.color.opacity(0.2))
                        .frame(width: 50, height: 50)
                    
                    Image(systemName: app.icon)
                        .font(.title2)
                        .foregroundColor(app.color)
                }
                
                Text(app.rawValue)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(isSelected ? app.color.opacity(0.1) : Color(.systemGray6))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? app.color : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

#Preview {
    UPIPaymentView(viewModel: PaymentViewModel(amount: 1299))
        .padding()
}
