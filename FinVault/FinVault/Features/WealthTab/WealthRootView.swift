import SwiftUI
import Charts

struct WealthRootView: View {
    @Bindable var viewModel: WealthViewModel
    let coordinator: WealthCoordinator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        content
            .navigationTitle("Wealth")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if case .loaded = viewModel.state {
                        Button {
                            coordinator.present(.finAI)
                        } label: {
                            Image(systemName: "sparkles")
                                .fontWeight(.semibold)
                        }
                        .accessibilityLabel("Open FinAI assistant")
                    }
                }
            }
            .task { await viewModel.onAppear() }
            .refreshable { await viewModel.reload() }
            .onAppear {
                viewModel.onNavigate = { route in coordinator.push(route) }
                viewModel.onPresentSheet = { sheet in coordinator.present(sheet) }
            }
            .accessibilityIdentifier("wealth.view")
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView(message: "Loading portfolio…")
        case .empty:
            emptyState
        case .loaded(let snapshot):
            loaded(snapshot)
        case .error(let error):
            ErrorView(error: error) { Task { await viewModel.reload() } }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 20) {
            Image(systemName: "chart.pie")
                .font(.system(size: 52))
                .foregroundStyle(.secondary)
            Text("Track your wealth across all accounts")
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
            Text("Link your first account to see net worth, holdings, and goals in one place.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            linkAccountButtons
        }
        .padding(30)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Track your wealth. Link an account to get started.")
    }

    private func loaded(_ snapshot: PortfolioSnapshot) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                heroCard(snapshot).finScrollReveal(reduceMotion: reduceMotion)
                aiAnalysisCard(snapshot).finScrollReveal(reduceMotion: reduceMotion)
                allocationSection(snapshot).finScrollReveal(reduceMotion: reduceMotion)
                breakdownSection(snapshot).finScrollReveal(reduceMotion: reduceMotion)
                sipsSection(snapshot).finScrollReveal(reduceMotion: reduceMotion)
                goalsSection(snapshot).finScrollReveal(reduceMotion: reduceMotion)
                linkAccountButtons.finScrollReveal(reduceMotion: reduceMotion)
                disclaimerFooter
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
        }
    }

    private func heroCard(_ s: PortfolioSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Net worth")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
                let isUp = s.netWorthDelta.amount >= 0
                Image(systemName: isUp ? "arrow.up.right" : "arrow.down.right")
                    .foregroundStyle(isUp ? FinColors.gain : FinColors.loss)
                    .font(.caption.weight(.bold))
                Text(String(format: "%.1f%%", abs(s.allTimeDeltaPercent)))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(isUp ? FinColors.gain : FinColors.loss)
            }

            Text(maskedMoney(s.netWorth))
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .accessibilityLabel("Net worth, \(maskedMoney(s.netWorth))")

            HStack(spacing: 16) {
                deltaLabel(label: "Today", delta: s.netWorthDelta, pct: s.netWorthDeltaPercent)
                deltaLabel(label: "All time", delta: s.allTimeDelta, pct: s.allTimeDeltaPercent)
                Spacer()
            }

            if !s.netWorthHistory.isEmpty {
                let isUp = s.netWorthDelta.amount >= 0
                let chartColor: Color = isUp ? FinColors.gain : FinColors.loss
                Chart(s.netWorthHistory, id: \.date) { point in
                    AreaMark(x: .value("Date", point.date), y: .value("₹", point.price))
                        .foregroundStyle(LinearGradient(colors: [chartColor.opacity(0.25), chartColor.opacity(0.03)],
                                                        startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.catmullRom)
                    LineMark(x: .value("Date", point.date), y: .value("₹", point.price))
                        .foregroundStyle(chartColor)
                        .interpolationMethod(.catmullRom)
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .frame(height: 100)
                .accessibilityHidden(true)
            }
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(FinColors.surfaceElevated))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Net worth \(maskedMoney(s.netWorth)), \(s.netWorthDelta.amount >= 0 ? "up" : "down") \(String(format: "%.2f%%", abs(s.netWorthDeltaPercent))) today. Tracker only.")
    }

    private func aiAnalysisCard(_ s: PortfolioSnapshot) -> some View {
        Button {
            coordinator.push(.aiAnalysis)
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(FinColors.accent.opacity(0.14))
                        .frame(width: 44, height: 44)
                    Image(systemName: "sparkles")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.tint)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Analyze with AI")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text("Get portfolio insights and next actions (not financial advice).")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FinColors.surfaceElevated))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Analyze portfolio with AI. Not financial advice.")
    }

    @ViewBuilder
    private func deltaLabel(label: String, delta: Money, pct: Double) -> some View {
        let isUp = delta.amount >= 0
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            HStack(spacing: 4) {
                Image(systemName: isUp ? "arrow.up" : "arrow.down")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(isUp ? FinColors.gain : FinColors.loss)
                Text(maskedMoney(delta))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isUp ? FinColors.gain : FinColors.loss)
                Text(String(format: "%.2f%%", abs(pct)))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func allocationSection(_ s: PortfolioSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Allocation", trailing: nil)
            let totalDouble = NSDecimalNumber(decimal: s.netWorth.amount).doubleValue
            if totalDouble > 0 {
                VStack(spacing: 12) {
                    Chart(s.assetClasses.filter { $0.currentValue.amount > 0 }, id: \.id) { cls in
                        SectorMark(
                            angle: .value("Value", NSDecimalNumber(decimal: cls.currentValue.amount).doubleValue),
                            innerRadius: .ratio(0.55),
                            angularInset: 2
                        )
                        .foregroundStyle(by: .value("Class", cls.assetClass.displayName))
                        .cornerRadius(4)
                        .accessibilityLabel("\(cls.assetClass.displayName), \(String(format: "%.1f", cls.allocationPercent))%")
                    }
                    .frame(height: 200)

                    donutLegend(s.assetClasses.filter { $0.currentValue.amount > 0 })
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FinColors.surfaceElevated))
            }
        }
    }

    private func donutLegend(_ classes: [AssetClassSummary]) -> some View {
        let cols = [GridItem(.flexible()), GridItem(.flexible())]
        return LazyVGrid(columns: cols, alignment: .leading, spacing: 8) {
            ForEach(classes) { cls in
                Button { viewModel.tapDonutSegment(cls.assetClass) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: cls.assetClass.systemImage)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(cls.assetClass.displayName)
                            .font(.caption)
                            .foregroundStyle(.primary)
                        Spacer()
                        Text(String(format: "%.0f%%", cls.allocationPercent))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func breakdownSection(_ s: PortfolioSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Breakdown", trailing: nil)
            let cols = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
            LazyVGrid(columns: cols, spacing: 12) {
                ForEach(s.assetClasses) { cls in
                    Button { viewModel.tapAssetClass(cls.assetClass) } label: {
                        AssetClassCard(summary: cls, masked: viewModel.preferences.hideAmounts)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func sipsSection(_ s: PortfolioSnapshot) -> some View {
        let activeSIPs = s.sips.filter { $0.isActive }.prefix(2)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("SIPs")
                    .font(.headline)
                Spacer()
                Button("See all") {
                    viewModel.tapSIPsSeeAll()
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            if activeSIPs.isEmpty {
                Text("No active SIPs")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 8) {
                    ForEach(Array(activeSIPs)) { sip in
                        Button { viewModel.tapSIP(sip) } label: {
                            SIPRowView(sip: sip, masked: viewModel.preferences.hideAmounts)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func goalsSection(_ s: PortfolioSnapshot) -> some View {
        let topGoals = s.goals.prefix(2)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Goals")
                    .font(.headline)
                Spacer()
                Button("See all") {
                    viewModel.tapGoalsSeeAll()
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            if topGoals.isEmpty {
                Text("No goals yet")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 8) {
                    ForEach(Array(topGoals)) { goal in
                        Button { viewModel.tapGoal(goal) } label: {
                            GoalRowView(goal: goal, masked: viewModel.preferences.hideAmounts)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var linkAccountButtons: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Link more accounts", trailing: nil)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach([WealthSheet.LinkKind.nps, .epf, .demat, .mutualFund, .gold, .fd], id: \.self) { kind in
                        Button {
                            viewModel.tapLinkAccount(kind)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: kind.systemImage)
                                    .font(.caption.weight(.semibold))
                                Text("+ \(kind.displayName)")
                                    .font(.caption.weight(.semibold))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(FinColors.accent.opacity(0.12)))
                            .foregroundStyle(.tint)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Link \(kind.displayName) account")
                    }
                }
            }
        }
    }

    private var disclaimerFooter: some View {
        Text("Values shown are for tracking only. FinVault does not execute trades.")
            .font(.caption2)
            .foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4)
            .accessibilityAddTraits(.isStaticText)
    }

    private func maskedMoney(_ money: Money) -> String {
        viewModel.preferences.hideAmounts ? "₹••••••" : money.formatted(locale: Locale(identifier: "en_IN"))
    }
}

private struct AssetClassCard: View {
    let summary: AssetClassSummary
    let masked: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: summary.assetClass.systemImage)
                    .font(.caption.weight(.semibold))
                    .frame(width: 28, height: 28)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(FinColors.accent.opacity(0.14)))
                Spacer()
                let isUp = summary.dayDelta.amount >= 0
                HStack(spacing: 2) {
                    Image(systemName: isUp ? "arrow.up" : "arrow.down")
                        .font(.caption2.weight(.bold))
                    Text(String(format: "%.1f%%", abs(summary.dayDeltaPercent)))
                        .font(.caption2.weight(.semibold))
                }
                .foregroundStyle(isUp ? FinColors.gain : FinColors.loss)
            }
            Text(summary.assetClass.displayName)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            Text(masked ? "₹••••••" : summary.currentValue.formatted(locale: Locale(identifier: "en_IN")))
                .font(.subheadline.weight(.bold))
                .monospacedDigit()

            if !summary.sparkline.isEmpty {
                let isUp = summary.dayDelta.amount >= 0
                Chart(Array(summary.sparkline.enumerated()), id: \.offset) { idx, val in
                    LineMark(x: .value("i", idx), y: .value("v", val))
                        .foregroundStyle(isUp ? FinColors.gain : FinColors.loss)
                        .interpolationMethod(.catmullRom)
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .frame(height: 36)
                .accessibilityHidden(true)
                .accessibilityLabel("\(summary.assetClass.displayName) sparkline, \(isUp ? "trending up" : "trending down") over 30 days")
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FinColors.surfaceElevated))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(summary.assetClass.displayName), \(masked ? "amount hidden" : summary.currentValue.formatted(locale: Locale(identifier: "en_IN"))), \(summary.dayDelta.amount >= 0 ? "up" : "down") \(String(format: "%.1f%%", abs(summary.dayDeltaPercent))) today")
    }
}

private struct SIPRowView: View {
    let sip: SIP
    let masked: Bool

    var body: some View {
        HStack {
            Circle()
                .fill(FinColors.accent.opacity(0.16))
                .frame(width: 36, height: 36)
                .overlay(Image(systemName: "chart.pie").font(.caption).foregroundStyle(.tint))
            VStack(alignment: .leading, spacing: 2) {
                Text(sip.fundName)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(masked ? "₹••••" : sip.monthlyAmount.formatted(locale: Locale(identifier: "en_IN")))/mo · \(sip.completedInstallments)/\(sip.totalInstallments) installments")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Circle()
                .fill(sip.isActive ? FinColors.gain : Color.orange)
                .frame(width: 8, height: 8)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(FinColors.surfaceElevated))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(sip.fundName), \(masked ? "amount hidden" : sip.monthlyAmount.formatted(locale: Locale(identifier: "en_IN"))) per month, \(sip.completedInstallments) of \(sip.totalInstallments) installments, \(sip.status.displayLabel)")
    }
}

private struct GoalRowView: View {
    let goal: FinancialGoal
    let masked: Bool

    var body: some View {
        HStack(spacing: 12) {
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
            VStack(alignment: .leading, spacing: 2) {
                Text(goal.name)
                    .font(.subheadline.weight(.semibold))
                let pct = Int(goal.progressFraction * 100)
                let current = masked ? "₹••••••" : goal.currentAmount.formatted(locale: Locale(identifier: "en_IN"))
                let target = masked ? "₹••••••" : goal.targetAmount.formatted(locale: Locale(identifier: "en_IN"))
                Text("\(pct)% · \(current) / \(target)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if goal.isOverdue {
                    Text("Goal date has passed")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.orange)
                }
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(FinColors.surfaceElevated))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(goal.name) goal, \(Int(goal.progressFraction * 100))% complete")
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        WealthRootView(
            viewModel: WealthViewModel(
                loadPortfolio: PreviewLoadPortfolioUseCase(),
                preferences: UserPreferences()
            ),
            coordinator: WealthCoordinator(container: AppContainer(launchArguments: []), preferences: UserPreferences())
        )
        .environment(UserPreferences())
    }
}

private struct PreviewLoadPortfolioUseCase: LoadPortfolioUseCasing {
    func execute() async throws -> PortfolioSnapshot { MockPortfolioRepository.seed() }
}
#endif
