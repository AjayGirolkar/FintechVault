//
//  NetBankingPaymentView.swift
//  ReferenceiOSProject
//
//  Created for FinTrackPro Payment Module
//

import SwiftUI

struct NetBankingPaymentView: View {
    @ObservedObject var viewModel: PaymentViewModel
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Net Banking")
                .font(.headline)
            
            popularBanksSection
            
            Divider()
                .padding(.vertical, 8)
            
            allBanksSection
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
    }
    
    // MARK: - Popular Banks Section
    
    private var popularBanksSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Popular Banks")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 12) {
                ForEach(Array(BankName.allCases.prefix(6))) { bank in
                    BankButton(
                        bank: bank,
                        isSelected: viewModel.selectedBank == bank,
                        onSelect: {
                            withAnimation(.spring(response: 0.3)) {
                                viewModel.selectedBank = bank
                            }
                        }
                    )
                }
            }
        }
    }
    
    // MARK: - All Banks Section
    
    private var allBanksSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Other Banks")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Menu {
                ForEach(BankName.allCases) { bank in
                    Button {
                        viewModel.selectedBank = bank
                    } label: {
                        HStack {
                            Image(systemName: bank.icon)
                            Text(bank.rawValue)
                            if viewModel.selectedBank == bank {
                                Spacer()
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                HStack {
                    if let selected = viewModel.selectedBank {
                        Image(systemName: selected.icon)
                        Text(selected.rawValue)
                            .fontWeight(.medium)
                    } else {
                        Text("Select your bank")
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.down")
                        .foregroundColor(.secondary)
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(10)
            }
            
            HStack(spacing: 4) {
                Image(systemName: "lock.shield.fill")
                    .font(.caption)
                    .foregroundColor(.green)
                Text("Secure net banking through your bank's official portal")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.top, 4)
        }
    }
}

// MARK: - Bank Button

struct BankButton: View {
    let bank: BankName
    let isSelected: Bool
    let onSelect: () -> Void
    
    var body: some View {
        Button(action: onSelect) {
            HStack {
                Image(systemName: bank.icon)
                    .foregroundColor(.orange)
                
                Text(bankShortName(bank))
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                
                Spacer()
                
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                }
            }
            .padding()
            .background(isSelected ? Color.orange.opacity(0.1) : Color(.systemGray6))
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isSelected ? Color.orange : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private func bankShortName(_ bank: BankName) -> String {
        switch bank {
        case .sbi: return "SBI"
        case .hdfc: return "HDFC"
        case .icici: return "ICICI"
        case .axis: return "Axis"
        case .kotak: return "Kotak"
        case .pnb: return "PNB"
        case .bob: return "BOB"
        case .canara: return "Canara"
        case .yes: return "Yes Bank"
        case .idfc: return "IDFC First"
        case .other: return "Other"
        }
    }
}

#Preview {
    NetBankingPaymentView(viewModel: PaymentViewModel(amount: 1299))
        .padding()
}
