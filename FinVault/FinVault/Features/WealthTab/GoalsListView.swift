import SwiftUI

struct GoalsListView: View {
    @Bindable var viewModel: GoalsListViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        content
            .navigationTitle("Goals")
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
            .refreshable { await viewModel.reload() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { viewModel.tapCreate() } label: {
                        Image(systemName: "plus")
                    }
                }
            }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView(message: "Loading goals…")
        case .empty:
            FinEmptyState(
                icon: "target",
                title: "No goals yet",
                message: "Set a financial goal to track your progress.",
                actionTitle: "Create goal",
                action: { viewModel.tapCreate() }
            )
        case .loaded(let goals):
            loaded(goals)
        case .error(let error):
            ErrorView(error: error) { Task { await viewModel.reload() } }
        }
    }

    private func loaded(_ goals: [FinancialGoal]) -> some View {
        List {
            ForEach(goals) { goal in
                Button { viewModel.tapGoal(goal.id) } label: {
                    GoalListRow(goal: goal)
                }
                .buttonStyle(.plain)
                .finScrollReveal(reduceMotion: reduceMotion)
            }
            Section {
                Text("Values shown are for tracking only. FinVault does not execute trades.")
                    .font(.caption2).foregroundStyle(.tertiary)
                    .accessibilityAddTraits(.isStaticText)
            }
        }
        .listStyle(.insetGrouped)
    }
}

private struct GoalListRow: View {
    let goal: FinancialGoal

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                goalRing
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(goal.name).font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(goal.targetAmount.formatted(locale: Locale(identifier: "en_IN")))
                            .font(.subheadline.weight(.bold)).monospacedDigit()
                    }
                    Text("By \(goal.targetDate, format: .dateTime.month(.abbreviated).year())")
                        .font(.caption).foregroundStyle(.secondary)
                    if goal.isOverdue {
                        Label("Goal date has passed", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption2.weight(.semibold)).foregroundStyle(.orange)
                    }
                }
            }
            ProgressView(value: goal.progressFraction)
                .tint(.accentColor)
            Text(String(format: "%.0f%% · %@ of %@",
                        goal.progressFraction * 100,
                        goal.currentAmount.formatted(locale: Locale(identifier: "en_IN")),
                        goal.targetAmount.formatted(locale: Locale(identifier: "en_IN"))))
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(goal.name) goal, \(Int(goal.progressFraction * 100))% complete")
    }

    private var goalRing: some View {
        ZStack {
            Circle()
                .stroke(Color(.systemFill), lineWidth: 4)
                .frame(width: 44, height: 44)
            Circle()
                .trim(from: 0, to: goal.progressFraction)
                .stroke(FinColors.accent, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .frame(width: 44, height: 44)
            Image(systemName: goal.icon)
                .font(.caption)
                .foregroundStyle(.tint)
        }
        .accessibilityHidden(true)
    }
}

