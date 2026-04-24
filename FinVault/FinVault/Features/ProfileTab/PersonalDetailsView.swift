import SwiftUI

struct PersonalDetailsView: View {
    @Bindable var viewModel: PersonalDetailsViewModel

    var body: some View {
        content
            .navigationTitle("Personal Details")
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
            .toolbar { toolbarItems }
            .alert("Error", isPresented: Binding(
                get: { viewModel.errorAlert != nil },
                set: { if !$0 { viewModel.errorAlert = nil } }
            )) {
                Button("OK") { viewModel.errorAlert = nil }
            } message: {
                Text(viewModel.errorAlert?.errorDescription ?? "An error occurred.")
            }
    }

    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        if viewModel.isEditing {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { viewModel.cancelEdit() }
            }
            ToolbarItem(placement: .confirmationAction) {
                if viewModel.isWorking {
                    ProgressView()
                } else {
                    Button("Save") { Task { await viewModel.saveEdit() } }
                        .fontWeight(.semibold)
                }
            }
        } else {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit") { viewModel.startEdit() }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView()
        case .error(let error):
            ErrorView(error: error, retry: { Task { await viewModel.onAppear() } })
        case .loaded(let profile):
            loadedForm(profile)
        }
    }

    @ViewBuilder
    private func loadedForm(_ profile: UserProfile) -> some View {
        Form {
            Section("Name") {
                if viewModel.isEditing {
                    LabeledContent("Full Name") {
                        TextField("Full Name", text: $viewModel.draftFullName)
                            .multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Display Name") {
                        TextField("Display Name", text: $viewModel.draftDisplayName)
                            .multilineTextAlignment(.trailing)
                    }
                } else {
                    profileRow("Full Name",    value: profile.fullName)
                    profileRow("Display Name", value: profile.displayName)
                    profileRow("Date of Birth", value: profile.dateOfBirth.formatted(date: .abbreviated, time: .omitted))
                }
            }

            Section("Contact") {
                if viewModel.isEditing {
                    LabeledContent("Email") {
                        TextField("Email", text: $viewModel.draftEmail)
                            .keyboardType(.emailAddress)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Phone") {
                        TextField("Phone", text: $viewModel.draftPhone)
                            .keyboardType(.phonePad)
                            .multilineTextAlignment(.trailing)
                    }
                } else {
                    profileRow("Email", value: profile.email)
                    profileRow("Phone", value: profile.phone)
                }
            }

            Section("UPI") {
                profileRow("Primary UPI ID", value: profile.primaryUPIID)
            }

            Section("Identity") {
                revealRow(
                    label: "PAN",
                    maskedValue: profile.pan.masked,
                    revealState: viewModel.panReveal,
                    isWorking: viewModel.isWorking,
                    onReveal: {
                        if let handler = viewModel.onReveal { handler(.pan) }
                        else { Task { await viewModel.reveal(field: .pan) } }
                    }
                )
                revealRow(
                    label: "Aadhaar",
                    maskedValue: profile.aadhaar.masked,
                    revealState: viewModel.aadhaarReveal,
                    isWorking: viewModel.isWorking,
                    onReveal: {
                        if let handler = viewModel.onReveal { handler(.aadhaar) }
                        else { Task { await viewModel.reveal(field: .aadhaar) } }
                    }
                )
                HStack(spacing: 6) {
                    Image(systemName: "lock.fill")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text("Revealing requires Face ID. Auto-hides after 15s.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .listRowBackground(Color.clear)
                .accessibilityHidden(true)
            }
        }
        .accessibilityIdentifier("personal.details.form")
    }

    @ViewBuilder
    private func profileRow(_ label: String, value: String) -> some View {
        LabeledContent(label) {
            Text(value)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func revealRow(
        label: String,
        maskedValue: String,
        revealState: PersonalDetailsViewModel.RevealState,
        isWorking: Bool,
        onReveal: @escaping () -> Void
    ) -> some View {
        HStack {
            Text(label)
            Spacer()
            switch revealState {
            case .masked:
                HStack(spacing: 8) {
                    Text(maskedValue)
                        .foregroundStyle(.secondary)
                        .monospaced()
                    Button("Reveal", action: onReveal)
                        .font(.caption)
                        .disabled(isWorking)
                }
            case .revealed(let plaintext):
                Text(plaintext)
                    .foregroundStyle(.primary)
                    .monospaced()
                    .accessibilityLabel("\(label) revealed")
            }
        }
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        PersonalDetailsView(viewModel: PersonalDetailsViewModel(
            loadUseCase: AppContainer(launchArguments: []).makeLoadProfileUseCase(),
            updateUseCase: AppContainer(launchArguments: []).makeUpdateProfileUseCase(),
            revealUseCase: AppContainer(launchArguments: []).makeRevealSensitiveFieldUseCase()
        ))
    }
    .environment(UserPreferences())
}
#endif
