import SwiftUI

struct AutopayCreateView: View {
    @Bindable var viewModel: AutopayCreateViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                billerSection
                settingsSection
                summarySection
            }
            .navigationTitle("New Autopay")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task { await viewModel.save() }
                    }
                    .disabled(!viewModel.isValid || viewModel.isSubmitting)
                }
            }
            .overlay {
                if viewModel.isSubmitting { loadingOverlay }
            }
            .alert("Error", isPresented: Binding(
                get: { viewModel.error != nil },
                set: { if !$0 { viewModel.error = nil } }
            )) {
                Button("OK", role: .cancel) { viewModel.error = nil }
            } message: {
                Text(viewModel.error?.errorDescription ?? "Something went wrong.")
            }
        }
    }

    private var billerSection: some View {
        Section("Biller") {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.accentColor.opacity(0.14))
                    .frame(width: 36, height: 36)
                    .overlay(
                        Image(systemName: viewModel.billerIcon)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.tint)
                    )
                VStack(alignment: .leading, spacing: 2) {
                    Text(viewModel.billerName)
                        .font(.body.weight(.semibold))
                }
            }
            .padding(.vertical, 2)
        }
    }

    private var settingsSection: some View {
        Section("Mandate settings") {
            HStack {
                Text("Max amount")
                Spacer()
                TextField("e.g. 2000", text: $viewModel.maxAmountText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 120)
            }

            Picker("Frequency", selection: $viewModel.frequency) {
                ForEach(AutopayMandate.Frequency.allCases, id: \.self) { freq in
                    Text(freq.displayName).tag(freq)
                }
            }

            DatePicker(
                "Start date",
                selection: $viewModel.startDate,
                in: Date()...,
                displayedComponents: .date
            )

            Toggle("Set end date", isOn: $viewModel.hasEndDate)

            if viewModel.hasEndDate {
                DatePicker(
                    "End date",
                    selection: $viewModel.endDate,
                    in: viewModel.startDate...,
                    displayedComponents: .date
                )
            }
        }
    }

    private var summarySection: some View {
        Section {
            Text(viewModel.summaryText)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isStaticText)

            Label("Face ID required to create", systemImage: "faceid")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        } header: {
            SectionHeader(title: "Summary", trailing: nil)
        }
    }

    private var loadingOverlay: some View {
        ZStack {
            Color.black.opacity(0.25).ignoresSafeArea()
            ProgressView("Authenticating…")
                .padding(24)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color(.systemBackground))
                )
        }
    }
}
