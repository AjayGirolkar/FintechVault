//
//  CardPaymentView.swift
//  ReferenceiOSProject
//
//  Created for FinTrackPro Payment Module
//

import SwiftUI

struct CardPaymentView: View {
    @ObservedObject var viewModel: PaymentViewModel
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Credit/Debit Card")
                .font(.headline)
            
            cardTypeSelector
            
            if !viewModel.savedCards.isEmpty && !viewModel.showAddNewCard {
                savedCardsSection
            } else {
                newCardForm
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
    }
    
    // MARK: - Card Type Selector
    
    private var cardTypeSelector: some View {
        HStack(spacing: 12) {
            ForEach(CardType.allCases, id: \.self) { type in
                Button {
                    viewModel.selectedCardType = type
                } label: {
                    HStack {
                        Image(systemName: type.icon)
                        Text(type.rawValue)
                            .font(.subheadline)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(viewModel.selectedCardType == type ? Color.blue : Color(.systemGray6))
                    .foregroundColor(viewModel.selectedCardType == type ? .white : .primary)
                    .cornerRadius(8)
                }
            }
        }
    }
    
    // MARK: - Saved Cards Section
    
    private var savedCardsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Saved Cards")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            ForEach(viewModel.savedCards) { card in
                SavedCardRow(
                    card: card,
                    isSelected: viewModel.selectedSavedCard?.id == card.id,
                    onSelect: {
                        viewModel.selectedSavedCard = card
                        viewModel.showAddNewCard = false
                    }
                )
            }
            
            Button {
                withAnimation {
                    viewModel.showAddNewCard = true
                    viewModel.selectedSavedCard = nil
                }
            } label: {
                HStack {
                    Image(systemName: "plus.circle.fill")
                    Text("Add New Card")
                        .fontWeight(.medium)
                }
                .foregroundColor(.blue)
                .padding()
                .frame(maxWidth: .infinity)
                .background(Color.blue.opacity(0.1))
                .cornerRadius(10)
            }
        }
    }
    
    // MARK: - New Card Form
    
    private var newCardForm: some View {
        VStack(spacing: 16) {
            if !viewModel.savedCards.isEmpty {
                Button {
                    withAnimation {
                        viewModel.showAddNewCard = false
                    }
                } label: {
                    HStack {
                        Image(systemName: "chevron.left")
                        Text("Back to Saved Cards")
                    }
                    .font(.subheadline)
                    .foregroundColor(.blue)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            
            VStack(alignment: .leading, spacing: 8) {
                Text("Card Number")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                TextField("1234 5678 9012 3456", text: $viewModel.cardNumber)
                    .keyboardType(.numberPad)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                    .onChange(of: viewModel.cardNumber) { _, newValue in
                        viewModel.cardNumber = viewModel.formatCardNumber(newValue)
                    }
            }
            
            VStack(alignment: .leading, spacing: 8) {
                Text("Card Holder Name")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                TextField("John Doe", text: $viewModel.cardHolderName)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                    .textInputAutocapitalization(.words)
            }
            
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Expiry Date")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    TextField("MM/YY", text: Binding(
                        get: {
                            if !viewModel.expiryMonth.isEmpty || !viewModel.expiryYear.isEmpty {
                                return "\(viewModel.expiryMonth)/\(viewModel.expiryYear)"
                            }
                            return ""
                        },
                        set: { newValue in
                            let digits = newValue.filter { $0.isNumber }
                            if digits.count >= 2 {
                                viewModel.expiryMonth = String(digits.prefix(2))
                                viewModel.expiryYear = String(digits.dropFirst(2).prefix(2))
                            } else {
                                viewModel.expiryMonth = digits
                                viewModel.expiryYear = ""
                            }
                        }
                    ))
                    .keyboardType(.numberPad)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                }
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("CVV")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    SecureField("123", text: $viewModel.cvv)
                        .keyboardType(.numberPad)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .onChange(of: viewModel.cvv) { _, newValue in
                            viewModel.cvv = String(newValue.prefix(3))
                        }
                }
            }
            
            HStack(spacing: 4) {
                Image(systemName: "lock.shield.fill")
                    .font(.caption)
                    .foregroundColor(.green)
                Text("Your card details are secure and encrypted")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.top, 4)
        }
    }
}

// MARK: - Saved Card Row

struct SavedCardRow: View {
    let card: SavedCard
    let isSelected: Bool
    let onSelect: () -> Void
    
    var body: some View {
        Button(action: onSelect) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(card.displayNumber)
                        .font(.system(.body, design: .monospaced))
                        .fontWeight(.medium)
                    
                    HStack {
                        Text(card.cardHolderName)
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Text("•")
                            .foregroundColor(.secondary)
                        
                        Text(card.expiryDisplay)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Text(card.bankName)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Image(systemName: card.type == .credit ? "creditcard" : "creditcard.fill")
                    .foregroundColor(.blue)
                
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                }
            }
            .padding()
            .background(isSelected ? Color.blue.opacity(0.1) : Color(.systemGray6))
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

#Preview {
    CardPaymentView(viewModel: PaymentViewModel(amount: 1299))
        .padding()
}
