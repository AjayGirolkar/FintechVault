import SwiftUI

struct BankTransferPaymentView: View {
    @Bindable var viewModel: PaymentViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Bank Transfer")
                .font(.headline)

            infoNote

            beneficiaryNameField
            accountNumberField
            confirmAccountField
            ifscField

            if !viewModel.ifscCode.isEmpty && viewModel.ifscCode.count == 11 {
                ifscInfo
            }

            securityNote
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
    }

    private var infoNote: some View {
        HStack(spacing: 8) {
            Image(systemName: "info.circle.fill")
                .foregroundColor(.teal)
            Text("Transfer directly to any bank account in India via NEFT/IMPS.")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(12)
        .background(Color.teal.opacity(0.08))
        .cornerRadius(8)
    }

    private var beneficiaryNameField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Beneficiary Name")
                .font(.subheadline)
                .foregroundColor(.secondary)
            TextField("Account holder name", text: $viewModel.beneficiaryName)
                .textFieldStyle(RoundedBorderTextFieldStyle())
                .textInputAutocapitalization(.words)
        }
    }

    private var accountNumberField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Account Number")
                .font(.subheadline)
                .foregroundColor(.secondary)
            SecureField("Enter account number", text: $viewModel.bankAccountNumber)
                .keyboardType(.numberPad)
                .textFieldStyle(RoundedBorderTextFieldStyle())
        }
    }

    private var confirmAccountField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Confirm Account Number")
                .font(.subheadline)
                .foregroundColor(.secondary)
            TextField("Re-enter account number", text: $viewModel.confirmBankAccountNumber)
                .keyboardType(.numberPad)
                .textFieldStyle(RoundedBorderTextFieldStyle())

            if !viewModel.confirmBankAccountNumber.isEmpty
                && viewModel.bankAccountNumber != viewModel.confirmBankAccountNumber {
                Label("Account numbers do not match", systemImage: "xmark.circle.fill")
                    .font(.caption)
                    .foregroundColor(.red)
            }
        }
    }

    private var ifscField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("IFSC Code")
                .font(.subheadline)
                .foregroundColor(.secondary)
            TextField("e.g. HDFC0001234", text: $viewModel.ifscCode)
                .textFieldStyle(RoundedBorderTextFieldStyle())
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .onChange(of: viewModel.ifscCode) { _, val in
                    viewModel.ifscCode = String(val.uppercased().prefix(11))
                }

            if !viewModel.ifscCode.isEmpty && viewModel.ifscCode.count < 11 {
                Label("IFSC must be 11 characters", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundColor(.orange)
            }
        }
    }

    private var ifscInfo: some View {
        HStack(spacing: 8) {
            Image(systemName: "building.columns.fill")
                .foregroundColor(.teal)
            VStack(alignment: .leading, spacing: 2) {
                Text(bankName(from: viewModel.ifscCode))
                    .font(.subheadline)
                    .fontWeight(.medium)
                Text("Branch code: \(viewModel.ifscCode.suffix(6))")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(12)
        .background(Color(.systemGray6))
        .cornerRadius(8)
    }

    private var securityNote: some View {
        HStack(spacing: 4) {
            Image(systemName: "lock.shield.fill")
                .font(.caption)
                .foregroundColor(.green)
            Text("Account details are encrypted and never stored")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    private func bankName(from ifsc: String) -> String {
        guard ifsc.count >= 4 else { return "Unknown Bank" }
        let prefix = String(ifsc.prefix(4))
        switch prefix {
        case "HDFC": return "HDFC Bank"
        case "ICIC": return "ICICI Bank"
        case "SBIN": return "State Bank of India"
        case "UTIB": return "Axis Bank"
        case "KKBK": return "Kotak Mahindra Bank"
        case "PUNB": return "Punjab National Bank"
        case "BARB": return "Bank of Baroda"
        case "CNRB": return "Canara Bank"
        case "YESB": return "Yes Bank"
        case "IDFB": return "IDFC First Bank"
        case "RATN": return "RBL Bank"
        case "INDB": return "IndusInd Bank"
        default:     return "Bank (\(prefix))"
        }
    }
}

#Preview {
    BankTransferPaymentView(viewModel: PaymentViewModel(amount: 5000))
        .padding()
}
