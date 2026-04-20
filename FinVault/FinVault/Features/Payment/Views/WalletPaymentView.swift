//
//  WalletPaymentView.swift
//  ReferenceiOSProject
//
//  Created for FinTrackPro Payment Module
//

import SwiftUI

struct WalletPaymentView: View {
    @ObservedObject var viewModel: PaymentViewModel
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Wallet Payment")
                .font(.headline)
            
            Text("Select your preferred wallet")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            walletsGrid
            
            HStack(spacing: 4) {
                Image(systemName: "info.circle.fill")
                    .font(.caption)
                    .foregroundColor(.blue)
                Text("Ensure your wallet has sufficient balance")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.top, 4)
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
    }
    
    // MARK: - Wallets Grid
    
    private var walletsGrid: some View {
        LazyVGrid(columns: [
            GridItem(.flexible()),
            GridItem(.flexible())
        ], spacing: 12) {
            ForEach(WalletProvider.allCases) { wallet in
                WalletButton(
                    wallet: wallet,
                    isSelected: viewModel.selectedWallet == wallet,
                    onSelect: {
                        withAnimation(.spring(response: 0.3)) {
                            viewModel.selectedWallet = wallet
                        }
                    }
                )
            }
        }
    }
}

// MARK: - Wallet Button

struct WalletButton: View {
    let wallet: WalletProvider
    let isSelected: Bool
    let onSelect: () -> Void
    
    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(walletColor.opacity(0.2))
                        .frame(width: 50, height: 50)
                    
                    Image(systemName: wallet.icon)
                        .font(.title2)
                        .foregroundColor(walletColor)
                }
                
                Text(wallet.rawValue)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(isSelected ? walletColor.opacity(0.1) : Color(.systemGray6))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? walletColor : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private var walletColor: Color {
        switch wallet {
        case .paytm: return .blue
        case .phonePe: return .purple
        case .amazonPay: return .orange
        case .mobikwik: return .red
        case .freecharge: return .green
        case .other: return .gray
        }
    }
}

#Preview {
    WalletPaymentView(viewModel: PaymentViewModel(amount: 1299))
        .padding()
}
