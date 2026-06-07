import SwiftUI

struct SupportTicketView: View {
    @State private var viewModel = SupportTicketViewModel()

    var body: some View {
        content
            .navigationTitle("Submit a Ticket")
            .navigationBarTitleDisplayMode(.inline)
            .accessibilityIdentifier("support.ticket")
            .alert("Submission Failed", isPresented: Binding(
                get: { if case .failed = viewModel.submitState { return true }; return false },
                set: { if !$0 { viewModel.dismissError() } }
            )) {
                Button("OK") { viewModel.dismissError() }
            } message: {
                if case .failed(let e) = viewModel.submitState {
                    Text(e.errorDescription ?? "An error occurred.")
                }
            }
    }

    @ViewBuilder
    private var content: some View {
        if case .submitted(let ticketID) = viewModel.submitState {
            successView(ticketID: ticketID)
        } else {
            formView
        }
    }

    private var formView: some View {
        List {
            Section("Category") {
                Picker("Category", selection: $viewModel.category) {
                    ForEach(SupportTicketViewModel.Category.allCases) { cat in
                        Label(cat.rawValue, systemImage: cat.systemImage).tag(cat)
                    }
                }
                .pickerStyle(.menu)
            }

            Section("Subject") {
                TextField("Brief description of your issue", text: $viewModel.subject)
                    .autocorrectionDisabled(false)
            }

            Section {
                TextEditor(text: $viewModel.body)
                    .frame(minHeight: 120)
            } header: {
                Text("Details")
            } footer: {
                Text("Please include as much detail as possible to help us resolve your issue faster.")
            }

            Section {
                Button {
                    Task { await viewModel.submit() }
                } label: {
                    HStack {
                        Spacer()
                        if viewModel.isSubmitting {
                            ProgressView().controlSize(.small).padding(.trailing, 8)
                            Text("Submitting…").fontWeight(.semibold)
                        } else {
                            Text("Submit Ticket").fontWeight(.semibold)
                        }
                        Spacer()
                    }
                }
                .disabled(!viewModel.canSubmit || viewModel.isSubmitting)
            }
        }
        .listStyle(.insetGrouped)
    }

    private func successView(ticketID: String) -> some View {
        VStack(spacing: 28) {
            Spacer()

            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 72))
                .foregroundStyle(FinColors.gain)

            VStack(spacing: 10) {
                Text("Ticket Submitted")
                    .font(.title2.bold())
                Text("Our support team will respond within 24 hours.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 6) {
                Text("Your reference number")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(ticketID)
                    .font(.title3.monospaced().bold())
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(Color(.systemGray5), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            Spacer()
        }
        .padding(.horizontal, 32)
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        SupportTicketView()
    }
}
#endif
