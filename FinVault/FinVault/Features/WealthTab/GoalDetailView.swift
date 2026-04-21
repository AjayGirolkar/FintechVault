import SwiftUI

struct GoalDetailView: View {
    @Bindable var viewModel: GoalDetailViewModel
    @State private var showDeleteAlert = false

    var body: some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
            .toolbar {
                if case .loaded = viewModel.state {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Edit") { viewModel.tapEdit() }
                    }
                }
            }
            .alert("Delete goal?", isPresented: $showDeleteAlert) {
                Button("Delete", role: .destructive) {
                    Task { await viewModel.confirmDelete() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This requires Face ID. The goal will be permanently removed.")
            }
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
        case .loaded(let goal):
            loaded(goal)
        case .error(let error):
            ErrorView(error: error) { Task { await viewModel.reload() } }
        }
    }

    private func loaded(_ goal: FinancialGoal) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if goal.isOverdue {
                    overdueBanner
                }
                progressRingCard(goal)
                detailCard(goal)
                deleteButton
                disclaimerFooter
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
        }
        .navigationTitle(goal.name)
    }

    private var overdueHeader: some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            Text("Goal date has passed. Update target?")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.orange)
            Spacer()
        }
    }

    private var overdueBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
            Text("Goal date has passed. Update your target?")
                .font(.subheadline.weight(.semibold))
        }
        .foregroundStyle(.orange)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.orange.opacity(0.1)))
    }

    private func progressRingCard(_ goal: FinancialGoal) -> some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(Color(.systemFill), lineWidth: 12)
                    .frame(width: 140, height: 140)
                Circle()
                    .trim(from: 0, to: goal.progressFraction)
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 140, height: 140)
                    .animation(.easeOut(duration: 0.6), value: goal.progressFraction)
                VStack(spacing: 4) {
                    Image(systemName: goal.icon).font(.title2).foregroundStyle(.tint)
                    Text(String(format: "%.0f%%", goal.progressFraction * 100))
                        .font(.system(.title, design: .rounded, weight: .bold))
                }
            }
            .accessibilityValue("\(Int(goal.progressFraction * 100))% complete")

            VStack(spacing: 4) {
                Text(goal.currentAmount.formatted(locale: Locale(identifier: "en_IN")))
                    .font(.headline.weight(.bold)).monospacedDigit()
                Text("of \(goal.targetAmount.formatted(locale: Locale(identifier: "en_IN")))")
                    .font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
            }
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(.secondarySystemBackground)))
    }

    private func detailCard(_ goal: FinancialGoal) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            infoRow(label: "Target date", value: goal.targetDate.formatted(.dateTime.month(.wide).day().year()))
            Divider()
            infoRow(label: "Monthly contribution", value: goal.monthlyContribution.formatted(locale: Locale(identifier: "en_IN")))
            Divider()
            infoRow(label: "Linked holdings", value: "\(goal.linkedHoldingIDs.count)")
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(.secondarySystemBackground)))
    }

    private var deleteButton: some View {
        Button {
            showDeleteAlert = true
        } label: {
            HStack {
                Image(systemName: "trash")
                Text("Delete goal")
                    .font(.subheadline.weight(.semibold))
                if viewModel.isDeleting { Spacer(); ProgressView() }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.red.opacity(0.1)))
            .foregroundStyle(.red)
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isDeleting)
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
}
