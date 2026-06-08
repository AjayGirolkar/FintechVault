import SwiftUI

struct SIPsListView: View {
    @Bindable var viewModel: SIPsListViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        content
            .navigationTitle("SIPs")
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
            .refreshable { await viewModel.reload() }
            .overlay(alignment: .bottom) {
                if let msg = viewModel.toastMessage {
                    Text(msg)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(FinColors.surface).shadow(radius: 4))
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .onAppear {
                            Task {
                                try? await Task.sleep(for: .seconds(2))
                                viewModel.toastMessage = nil
                            }
                        }
                        .padding(.bottom, 20)
                }
            }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView(message: "Loading SIPs…")
        case .empty:
            FinEmptyState(icon: "calendar.badge.clock", title: "No SIPs", message: "Your systematic investment plans will appear here.")
        case .loaded(let sips):
            loaded(sips)
        case .error(let error):
            ErrorView(error: error) { Task { await viewModel.reload() } }
        }
    }

    private func loaded(_ sips: [SIP]) -> some View {
        List {
            let active = sips.filter { $0.isActive }
            let paused = sips.filter { if case .paused = $0.status { return true }; return false }
            let cancelled = sips.filter { if case .cancelled = $0.status { return true }; return false }

            if !active.isEmpty {
                Section("Active") {
                    ForEach(active) { sip in sipRow(sip).finScrollReveal(reduceMotion: reduceMotion) }
                }
            }
            if !paused.isEmpty {
                Section("Paused") {
                    ForEach(paused) { sip in sipRow(sip).finScrollReveal(reduceMotion: reduceMotion) }
                }
            }
            if !cancelled.isEmpty {
                Section("Cancelled") {
                    ForEach(cancelled) { sip in sipRow(sip).finScrollReveal(reduceMotion: reduceMotion) }
                }
            }
            Section {
                Text("Values shown are for tracking only. FinVault does not execute trades.")
                    .font(.caption2).foregroundStyle(.tertiary)
                    .accessibilityAddTraits(.isStaticText)
            }
        }
        .listStyle(.insetGrouped)
    }

    private func sipRow(_ sip: SIP) -> some View {
        Button { viewModel.tapSIP(sip.id) } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(sip.fundName).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Spacer()
                    Text(sip.monthlyAmount.formatted(locale: Locale(identifier: "en_IN")) + "/mo")
                        .font(.subheadline.weight(.semibold)).monospacedDigit()
                }
                HStack {
                    ProgressView(value: Double(sip.completedInstallments), total: Double(sip.totalInstallments))
                        .tint(.accentColor)
                    Text("\(sip.completedInstallments)/\(sip.totalInstallments)")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .accessibilityValue("\(sip.completedInstallments) of \(sip.totalInstallments) installments complete")
                if sip.isActive, let next = sip.nextInstallmentDate {
                    Text("Next: \(next, format: .dateTime.month(.abbreviated).day().year())")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            sipSwipeActions(sip)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(sip.fundName), \(sip.monthlyAmount.formatted(locale: Locale(identifier: "en_IN"))) per month, \(sip.status.displayLabel)")
        .accessibilityHint("Swipe for actions")
    }

    @ViewBuilder
    private func sipSwipeActions(_ sip: SIP) -> some View {
        switch sip.status {
        case .active:
            Button(role: .none) {
                Task { await viewModel.pause(sipID: sip.id) }
            } label: {
                Label("Pause", systemImage: "pause.fill")
            }
            .tint(.orange)
        case .paused:
            Button(role: .none) {
                Task { await viewModel.resume(sipID: sip.id) }
            } label: {
                Label("Resume", systemImage: "play.fill")
            }
            .tint(FinColors.gain)
            Button(role: .destructive) {
                Task { await viewModel.cancel(sipID: sip.id) }
            } label: {
                Label("Cancel", systemImage: "xmark.circle.fill")
            }
        case .cancelled:
            EmptyView()
        }
    }
}
