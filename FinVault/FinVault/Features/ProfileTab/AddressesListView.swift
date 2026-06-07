import SwiftUI

struct AddressesListView: View {
    @Bindable var viewModel: AddressesListViewModel

    var body: some View {
        content
            .navigationTitle("Saved Addresses")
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
        case .loaded(let addresses):
            addressList(addresses)
        }
    }

    private var emptyState: some View {
        ContentUnavailableView(
            "No Addresses",
            systemImage: "location.slash",
            description: Text("Add your home or work address.")
        )
    }

    @ViewBuilder
    private func addressList(_ addresses: [Address]) -> some View {
        List {
            ForEach(addresses) { address in
                AddressRow(address: address) {
                    viewModel.edit(address)
                } onSetPrimary: {
                    Task { await viewModel.setPrimary(id: address.id) }
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button(role: .destructive) {
                        Task { await viewModel.delete(id: address.id) }
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                    if !address.isPrimary {
                        Button {
                            Task { await viewModel.setPrimary(id: address.id) }
                        } label: {
                            Label("Primary", systemImage: "star.fill")
                        }
                        .tint(.orange)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .accessibilityIdentifier("addresses.list")
    }
}

private struct AddressRow: View {
    let address: Address
    let onEdit: () -> Void
    let onSetPrimary: () -> Void

    var body: some View {
        Button(action: onEdit) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: address.isPrimary ? "star.fill" : "location")
                    .foregroundStyle(address.isPrimary ? FinColors.warning : .secondary)
                    .frame(width: 20)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(address.label)
                            .fontWeight(.medium)
                            .foregroundStyle(.primary)
                        if address.isPrimary {
                            Text("Primary")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(FinColors.warning, in: Capsule())
                        }
                    }
                    Text(formattedAddress)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }

    private var formattedAddress: String {
        var parts = [address.line1]
        if let l2 = address.line2, !l2.isEmpty { parts.append(l2) }
        parts.append(contentsOf: [address.city, address.state, address.pincode])
        return parts.joined(separator: ", ")
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        AddressesListView(viewModel: AddressesListViewModel(
            loadUseCase: AppContainer(launchArguments: []).makeLoadProfileUseCase(),
            addressUseCase: AppContainer(launchArguments: []).makeUpsertAddressUseCase(),
            onNavigate: { _ in }
        ))
    }
    .environment(UserPreferences())
}
#endif
