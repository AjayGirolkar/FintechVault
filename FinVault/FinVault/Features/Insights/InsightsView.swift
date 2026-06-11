import SwiftUI
import Charts

struct InsightsView: View {
    @Bindable var viewModel: SpendingInsightsViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        content
            .navigationTitle("Insights")
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
            .refreshable { await viewModel.reload() }
            .accessibilityIdentifier("insights.view")
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            ProgressView("Loading…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .empty:
            FinEmptyState(
                icon: "chart.pie",
                title: "No spending yet",
                message: "Once you make a few payments, your monthly breakdown shows up here."
            )
        case .error(let error):
            ErrorView(error: error) { Task { await viewModel.reload() } }
        case .loaded(let insights):
            loaded(insights)
        }
    }

    private func loaded(_ insights: SpendingInsights) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FinSpacing.lg) {
                summaryHeader(insights)
                donutSection(insights)
                trendSection(insights)
                categoryList(insights)
                Text("Spend excludes income, refunds and incoming transfers.")
                    .font(FinTypography.caption())
                    .foregroundStyle(FinColors.textSecondary)
            }
            .padding(.horizontal, FinSpacing.md)
            .padding(.vertical, FinSpacing.md)
        }
    }

    // MARK: - Summary

    private func summaryHeader(_ insights: SpendingInsights) -> some View {
        FinCard {
            VStack(alignment: .leading, spacing: FinSpacing.xs) {
                Text("Spent this month")
                    .font(FinTypography.caption())
                    .foregroundStyle(FinColors.textSecondary)
                FinAmountText(money: insights.currentMonthTotal, style: .hero)
                    .foregroundStyle(FinColors.textPrimary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Spent this month, \(insights.currentMonthTotal.formatted(locale: Locale(identifier: "en_IN")))")
    }

    // MARK: - Donut

    private func donutSection(_ insights: SpendingInsights) -> some View {
        FinCard {
            VStack(alignment: .leading, spacing: FinSpacing.sm) {
                Text("Category breakdown")
                    .font(FinTypography.sectionTitle())
                    .foregroundStyle(FinColors.textPrimary)

                Chart(insights.categories) { item in
                    SectorMark(
                        angle: .value("Amount", NSDecimalNumber(decimal: item.total.amount).doubleValue),
                        innerRadius: .ratio(0.58),
                        angularInset: 2
                    )
                    .foregroundStyle(by: .value("Category", item.category.displayName))
                    .cornerRadius(4)
                    .accessibilityLabel(item.category.displayName)
                    .accessibilityValue(item.total.formatted(locale: Locale(identifier: "en_IN")))
                }
                .frame(height: 200)
                .accessibilityLabel("Spending breakdown by category donut chart")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - 6-month trend

    private func trendSection(_ insights: SpendingInsights) -> some View {
        FinCard {
            VStack(alignment: .leading, spacing: FinSpacing.sm) {
                Text("6-month trend")
                    .font(FinTypography.sectionTitle())
                    .foregroundStyle(FinColors.textPrimary)

                Chart(insights.monthlyTrend) { point in
                    BarMark(
                        x: .value("Month", point.monthStart, unit: .month),
                        y: .value("Spend", NSDecimalNumber(decimal: point.total.amount).doubleValue)
                    )
                    .foregroundStyle(FinColors.accent)
                    .cornerRadius(FinSpacing.xs)
                    .accessibilityLabel(Self.monthLabel(point.monthStart))
                    .accessibilityValue(point.total.formatted(locale: Locale(identifier: "en_IN")))
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .month)) { value in
                        AxisValueLabel(format: .dateTime.month(.narrow))
                    }
                }
                .frame(height: 180)
                .accessibilityLabel("Total monthly spend over the last 6 months bar chart")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Category list

    private func categoryList(_ insights: SpendingInsights) -> some View {
        VStack(alignment: .leading, spacing: FinSpacing.sm) {
            Text("Categories")
                .font(FinTypography.sectionTitle())
                .foregroundStyle(FinColors.textPrimary)

            VStack(spacing: FinSpacing.xs) {
                ForEach(insights.categories) { item in
                    categoryRow(item)
                }
            }
        }
    }

    private func categoryRow(_ item: CategorySpend) -> some View {
        FinCard {
            HStack(spacing: FinSpacing.sm) {
                Image(systemName: item.category.systemImage)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(FinColors.accent)
                    .frame(width: 28)
                Text(item.category.displayName)
                    .font(FinTypography.body())
                    .foregroundStyle(FinColors.textPrimary)
                Spacer()
                VStack(alignment: .trailing, spacing: FinSpacing.xs) {
                    FinAmountText(money: item.total, style: .primary)
                        .foregroundStyle(FinColors.textPrimary)
                    if item.monthOverMonthDelta.amount != 0 {
                        FinDeltaPill(delta: item.monthOverMonthDelta, percent: item.monthOverMonthPercent)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Self.rowLabel(item))
    }

    // MARK: - Labels

    private static func monthLabel(_ date: Date) -> String {
        date.formatted(.dateTime.month(.wide).year())
    }

    private static func rowLabel(_ item: CategorySpend) -> String {
        let amount = item.total.formatted(locale: Locale(identifier: "en_IN"))
        guard item.monthOverMonthDelta.amount != 0 else {
            return "\(item.category.displayName), \(amount)"
        }
        let direction = item.monthOverMonthDelta.amount < 0 ? "down" : "up"
        return "\(item.category.displayName), \(amount), \(direction) \(String(format: "%.1f", abs(item.monthOverMonthPercent))) percent versus last month"
    }
}
