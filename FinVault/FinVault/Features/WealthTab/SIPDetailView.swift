import SwiftUI

struct SIPDetailView: View {
    @Bindable var viewModel: SIPDetailViewModel

    var body: some View {
        content
            .navigationTitle("SIP Detail")
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
            .overlay(alignment: .bottom) {
                if let msg = viewModel.toastMessage {
                    Text(msg)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(Capsule().fill(Color(.systemBackground)).shadow(radius: 4))
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .onAppear {
                            Task { try? await Task.sleep(for: .seconds(2)); viewModel.toastMessage = nil }
                        }
                        .padding(.bottom, 20)
                }
            }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView(message: "Loading…")
        case .loaded(let sip):
            loaded(sip)
        case .error(let error):
            ErrorView(error: error) { Task { await viewModel.reload() } }
        }
    }

    private func loaded(_ sip: SIP) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                infoCard(sip)
                progressCard(sip)
                if !isTerminal(sip.status) { actionButtons(sip) }
                disclaimerFooter
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
        }
        .navigationTitle(sip.fundName)
    }

    private func infoCard(_ sip: SIP) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            infoRow(label: "Monthly amount", value: sip.monthlyAmount.formatted(locale: Locale(identifier: "en_IN")))
            Divider()
            infoRow(label: "Status", value: sip.status.displayLabel)
            Divider()
            infoRow(label: "Started", value: sip.startDate.formatted(.dateTime.month(.abbreviated).day().year()))
            if let next = sip.nextInstallmentDate {
                Divider()
                infoRow(label: "Next instalment", value: next.formatted(.dateTime.month(.abbreviated).day().year()))
            }
            if case .cancelled(let on) = sip.status {
                Divider()
                infoRow(label: "Cancelled on", value: on.formatted(.dateTime.month(.abbreviated).day().year()))
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(.secondarySystemBackground)))
    }

    private func progressCard(_ sip: SIP) -> some View {
        VStack(spacing: 12) {
            HStack {
                Text("Progress")
                    .font(.headline)
                Spacer()
                Text("\(sip.completedInstallments) / \(sip.totalInstallments) months")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            let fraction = Double(sip.completedInstallments) / Double(max(sip.totalInstallments, 1))
            ProgressView(value: fraction)
                .tint(.accentColor)
                .scaleEffect(x: 1, y: 1.5)
            Text(String(format: "%.0f%% complete", fraction * 100))
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .accessibilityValue("\(Int(fraction * 100))% complete, \(sip.completedInstallments) of \(sip.totalInstallments) installments")
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(.secondarySystemBackground)))
    }

    @ViewBuilder
    private func actionButtons(_ sip: SIP) -> some View {
        VStack(spacing: 10) {
            if sip.isActive {
                actionButton(title: "Pause SIP", color: .orange, systemImage: "pause.fill") {
                    Task { await viewModel.pause() }
                }
            } else if case .paused = sip.status {
                actionButton(title: "Resume SIP", color: .green, systemImage: "play.fill") {
                    Task { await viewModel.resume() }
                }
                actionButton(title: "Cancel SIP", color: .red, systemImage: "xmark.circle.fill") {
                    Task { await viewModel.cancel() }
                }
            }
        }
    }

    private func actionButton(title: String, color: Color, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Image(systemName: systemImage)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                if viewModel.isProcessing {
                    Spacer()
                    ProgressView().tint(.white)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(color))
            .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isProcessing)
        .accessibilityHint("Requires Face ID")
    }

    private var disclaimerFooter: some View {
        Text("Values shown are for tracking only. FinVault does not execute trades.")
            .font(.caption2).foregroundStyle(.tertiary)
            .accessibilityAddTraits(.isStaticText)
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack {
            Text(label).font(.subheadline).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.subheadline.weight(.semibold))
        }
        .padding(.vertical, 10)
    }

    private func isTerminal(_ status: SIP.Status) -> Bool {
        if case .cancelled = status { return true }
        return false
    }
}
