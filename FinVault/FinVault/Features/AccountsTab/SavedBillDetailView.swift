import SwiftUI

struct SavedBillDetailView: View {
    @Bindable var viewModel: SavedBillDetailViewModel

    var body: some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView()
        case .error(let error):
            ErrorView(error: error) { Task { await viewModel.reload() } }
        case .loaded(let bill, let mandate):
            loaded(bill: bill, mandate: mandate)
        }
    }

    private func loaded(bill: SavedBill, mandate: AutopayMandate?) -> some View {
        List {
            billerInfoSection(bill)
            autopaySection(bill: bill, mandate: mandate)
            actionsSection
        }
        .listStyle(.insetGrouped)
        .navigationTitle(bill.nickname ?? bill.billerName)
    }

    private func billerInfoSection(_ bill: SavedBill) -> some View {
        Section {
            LabeledRow(label: "Biller", value: bill.billerName)
            if let nick = bill.nickname { LabeledRow(label: "Nickname", value: nick) }
            LabeledRow(label: "Due date", value: bill.dueDate.formatted(date: .abbreviated, time: .omitted))
            LabeledRow(
                label: "Amount due",
                value: bill.amountDue.formatted(locale: .init(identifier: "en_IN"))
            )
        } header: {
            SectionHeader(title: "Biller info", trailing: nil)
        }
    }

    private func autopaySection(bill: SavedBill, mandate: AutopayMandate?) -> some View {
        Section {
            if let mandate {
                LabeledRow(label: "Status", value: "Active")
                LabeledRow(
                    label: "Max amount",
                    value: mandate.maxAmount.formatted(locale: .init(identifier: "en_IN"))
                )
                LabeledRow(label: "Frequency", value: mandate.frequency.displayName)
                LabeledRow(
                    label: "Started",
                    value: mandate.startDate.formatted(date: .abbreviated, time: .omitted)
                )
                if let end = mandate.endDate {
                    LabeledRow(label: "Ends", value: end.formatted(date: .abbreviated, time: .omitted))
                }

                Button(role: .destructive) {
                    viewModel.tapRevokeAutopay()
                } label: {
                    Label("Revoke autopay", systemImage: "lock.fill")
                        .foregroundStyle(FinColors.loss)
                }
                .accessibilityLabel("Revoke autopay mandate. Biometric authentication required.")
            } else {
                HStack {
                    Image(systemName: "repeat.circle")
                        .foregroundStyle(.secondary)
                    Text("No autopay set up")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Set up") { viewModel.tapCreateAutopay() }
                        .font(.subheadline.weight(.semibold))
                }
            }
        } header: {
            SectionHeader(title: "Autopay", trailing: nil)
        }
    }

    private var actionsSection: some View {
        Section {
            Button { viewModel.tapPayNow() } label: {
                Label("Pay now", systemImage: "arrow.up.circle.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.tint)
            }
        }
    }
}

private struct LabeledRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.trailing)
        }
    }
}
