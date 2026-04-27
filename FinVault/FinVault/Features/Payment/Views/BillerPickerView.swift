import SwiftUI

struct BillerPickerView: View {
    @Bindable var viewModel: PaymentViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Bill Payment")
                .font(.headline)

            categoryGrid
            billerPicker
            customerIdField
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
    }

    private var categoryGrid: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Category")
                .font(.subheadline)
                .foregroundColor(.secondary)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(BillerCategory.allCases) { category in
                    BillerCategoryButton(
                        category: category,
                        isSelected: viewModel.selectedBillerCategory == category,
                        onSelect: {
                            viewModel.selectedBillerCategory = category
                            viewModel.selectedBiller = ""
                            viewModel.billerCustomerId = ""
                        }
                    )
                }
            }
        }
    }

    private var billerPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Select Biller")
                .font(.subheadline)
                .foregroundColor(.secondary)

            Menu {
                ForEach(viewModel.selectedBillerCategory.billers, id: \.self) { biller in
                    Button(biller) {
                        viewModel.selectedBiller = biller
                        viewModel.billerCustomerId = ""
                    }
                }
            } label: {
                HStack {
                    Text(viewModel.selectedBiller.isEmpty ? "Choose \(viewModel.selectedBillerCategory.rawValue) provider" : viewModel.selectedBiller)
                        .foregroundColor(viewModel.selectedBiller.isEmpty ? .secondary : .primary)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(12)
                .background(Color(.systemGray6))
                .cornerRadius(10)
            }
        }
    }

    private var customerIdField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(customerIdLabel)
                .font(.subheadline)
                .foregroundColor(.secondary)

            TextField(customerIdPlaceholder, text: $viewModel.billerCustomerId)
                .keyboardType(customerIdKeyboardType)
                .textFieldStyle(RoundedBorderTextFieldStyle())
                .disabled(viewModel.selectedBiller.isEmpty)
                .opacity(viewModel.selectedBiller.isEmpty ? 0.5 : 1)

            if viewModel.selectedBiller.isEmpty {
                Text("Select a biller first")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    private var customerIdLabel: String {
        switch viewModel.selectedBillerCategory {
        case .electricity, .gas, .water, .dth: return "Consumer Number"
        case .broadband, .postpaid:             return "Mobile/Account Number"
        case .insurance:                        return "Policy Number"
        case .creditCard:                       return "Card Number (last 4 digits)"
        }
    }

    private var customerIdPlaceholder: String {
        switch viewModel.selectedBillerCategory {
        case .electricity, .gas, .water:  return "e.g. 1234567890"
        case .dth:                         return "e.g. STB ID / VC Number"
        case .broadband, .postpaid:        return "e.g. 9876543210"
        case .insurance:                   return "e.g. P-12345678"
        case .creditCard:                  return "e.g. 1234"
        }
    }

    private var customerIdKeyboardType: UIKeyboardType {
        switch viewModel.selectedBillerCategory {
        case .electricity, .water, .dth, .gas, .postpaid, .broadband: return .numberPad
        case .insurance, .creditCard: return .default
        }
    }
}

// MARK: - BillerCategoryButton

private struct BillerCategoryButton: View {
    let category: BillerCategory
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: 6) {
                Image(systemName: category.icon)
                    .font(.title3)
                    .foregroundColor(isSelected ? .white : category.color)
                Text(category.rawValue)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundColor(isSelected ? .white : .primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(isSelected ? category.color : Color(.systemGray6))
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isSelected ? category.color : Color.clear, lineWidth: 1.5)
            )
        }
    }
}

#Preview {
    BillerPickerView(viewModel: PaymentViewModel(amount: 850))
        .padding()
}
