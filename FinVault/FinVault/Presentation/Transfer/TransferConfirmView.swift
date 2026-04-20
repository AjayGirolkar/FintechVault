import SwiftUI

struct TransferConfirmView: View {
    @Bindable var viewModel: TransferConfirmViewModel

    var body: some View {
        VStack(spacing: 20) {
            amountCard
            routingCard
            if let memo = viewModel.request.memo {
                memoCard(memo)
            }
            Spacer()
            if case .error(let error) = viewModel.state {
                Text(error.errorDescription ?? "")
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .accessibilityIdentifier("transfer.confirm.error")
            }
            submitButton
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .navigationTitle("Confirm")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("transfer.confirm.view")
    }

    private var amountCard: some View {
        VStack(spacing: 6) {
            Text("Transfer")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text(viewModel.request.amount.formatted())
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .accessibilityIdentifier("transfer.confirm.amount")
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
    }

    private var routingCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            row(label: "From", account: viewModel.source)
            Divider()
            row(label: "To", account: viewModel.destination)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
    }

    private func row(label: String, account: Account?) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(account?.displayName ?? "—")
                    .font(.body.weight(.semibold))
            }
            Spacer()
            Text("••\(account?.accountNumberSuffix ?? "----")")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func memoCard(_ memo: String) -> some View {
        HStack {
            Image(systemName: "text.bubble")
                .foregroundStyle(.secondary)
            Text(memo)
                .font(.footnote)
            Spacer()
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
    }

    private var submitButton: some View {
        Button {
            Task { await viewModel.submitTransfer() }
        } label: {
            HStack {
                if viewModel.state == .submitting {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "faceid")
                }
                Text(buttonLabel)
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(viewModel.state == .submitting)
        .padding(.bottom, 8)
        .accessibilityIdentifier("transfer.confirm.submit")
    }

    private var buttonLabel: String {
        switch viewModel.state {
        case .submitting: return "Authorizing…"
        default:          return "Authorize & Send"
        }
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        TransferConfirmView(viewModel: TransferConfirmViewModel(
            request: PreviewFactory.transferRequest,
            accounts: PreviewFactory.accounts,
            submit: PreviewSubmitTransferUseCase()
        ))
    }
}
#endif
