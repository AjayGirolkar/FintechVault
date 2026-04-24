import SwiftUI

struct BeneficiariesListView: View {
    @Bindable var viewModel: BeneficiariesListViewModel

    var body: some View {
        content
            .navigationTitle("Beneficiaries")
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { viewModel.addNew() } label: {
                        Image(systemName: "plus")
                    }
                    .disabled(viewModel.isWorking)
                }
            }
            .alert("Error", isPresented: Binding(
                get: { viewModel.errorAlert != nil },
                set: { if !$0 { viewModel.errorAlert = nil } }
            )) {
                Button("OK") { viewModel.errorAlert = nil }
            } message: {
                Text(viewModel.errorAlert?.errorDescription ?? "An error occurred.")
            }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView()
        case .error(let error):
            ErrorView(error: error, retry: { Task { await viewModel.onAppear() } })
        case .empty:
            emptyState
        case .loaded(let beneficiaries):
            beneficiaryList(beneficiaries)
        }
    }

    private var emptyState: some View {
        ContentUnavailableView(
            "No Beneficiaries",
            systemImage: "person.badge.minus",
            description: Text("Add a beneficiary to make transfers faster.")
        )
    }

    @ViewBuilder
    private func beneficiaryList(_ beneficiaries: [Beneficiary]) -> some View {
        List {
            let favourites = beneficiaries.filter(\.isFavourite)
            let others = beneficiaries.filter { !$0.isFavourite }

            if !favourites.isEmpty {
                Section("Favourites") {
                    ForEach(favourites) { beneficiary in
                        beneficiaryRow(beneficiary)
                    }
                }
            }

            if !others.isEmpty {
                Section(favourites.isEmpty ? "" : "Others") {
                    ForEach(others) { beneficiary in
                        beneficiaryRow(beneficiary)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .accessibilityIdentifier("beneficiaries.list")
    }

    @ViewBuilder
    private func beneficiaryRow(_ beneficiary: Beneficiary) -> some View {
        Button { viewModel.edit(beneficiary) } label: {
            BeneficiaryRow(beneficiary: beneficiary)
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                Task { await viewModel.delete(id: beneficiary.id) }
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                Task { await viewModel.toggleFavourite(id: beneficiary.id, isFavourite: !beneficiary.isFavourite) }
            } label: {
                Label(
                    beneficiary.isFavourite ? "Unfavourite" : "Favourite",
                    systemImage: beneficiary.isFavourite ? "star.slash.fill" : "star.fill"
                )
            }
            .tint(beneficiary.isFavourite ? .gray : .yellow)
        }
    }
}

private struct BeneficiaryRow: View {
    let beneficiary: Beneficiary

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color.accentColor.opacity(0.12))
                    .frame(width: 40, height: 40)
                Text(initials)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(beneficiary.displayName)
                        .fontWeight(.medium)
                        .foregroundStyle(.primary)
                    if beneficiary.isFavourite {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(.yellow)
                    }
                }
                if let vpa = beneficiary.vpa {
                    Text(vpa)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if let bank = beneficiary.bankName {
                    Text(bank)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }

            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }

    private var initials: String {
        beneficiary.displayName
            .split(separator: " ")
            .prefix(2)
            .compactMap(\.first)
            .map(String.init)
            .joined()
            .uppercased()
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        BeneficiariesListView(viewModel: BeneficiariesListViewModel(
            useCase: AppContainer(launchArguments: []).makeManageBeneficiariesUseCase(),
            onNavigate: { _ in }
        ))
    }
    .environment(UserPreferences())
}
#endif
