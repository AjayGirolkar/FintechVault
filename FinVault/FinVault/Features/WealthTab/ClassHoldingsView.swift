import SwiftUI
import Charts

struct ClassHoldingsView: View {
    @Bindable var viewModel: ClassHoldingsViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        content
            .navigationTitle(viewModel.assetClass.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
            .refreshable { await viewModel.reload() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        ForEach(ClassHoldingsViewModel.SortOrder.allCases, id: \.self) { order in
                            Button(order.rawValue) {
                                viewModel.sortOrder = order
                                viewModel.applySort()
                            }
                        }
                    } label: {
                        Label("Sort", systemImage: "arrow.up.arrow.down")
                    }
                }
            }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView(message: "Loading…")
        case .empty:
            FinEmptyState(icon: "chart.pie", title: "No \(viewModel.assetClass.displayName) holdings", message: "Link an account to see holdings here.")
        case .loaded(let holdings):
            loaded(holdings)
        case .error(let error):
            ErrorView(error: error) { Task { await viewModel.reload() } }
        }
    }

    private func loaded(_ holdings: [Holding]) -> some View {
        List {
            Section {
                classHeader(holdings)
                    .listRowInsets(.init())
                    .listRowBackground(Color.clear)
            }
            Section {
                ForEach(holdings) { holding in
                    Button { viewModel.tapHolding(holding.id) } label: {
                        HoldingRowView(holding: holding)
                    }
                    .buttonStyle(.plain)
                    .finScrollReveal(reduceMotion: reduceMotion)
                }
            } footer: {
                HStack {
                    Image(systemName: "clock")
                        .font(.caption2)
                    Text("Prices may be delayed")
                        .font(.caption2)
                }
                .foregroundStyle(.tertiary)
                .padding(.vertical, 4)
                .accessibilityAddTraits(.isStaticText)
            }
            disclaimerSection
        }
        .listStyle(.insetGrouped)
    }

    private func classHeader(_ holdings: [Holding]) -> some View {
        let current = holdings.reduce(Decimal(0)) { $0 + $1.currentValue.amount }
        let invested = holdings.reduce(Decimal(0)) { $0 + $1.investedValue.amount }
        let dayDelta = holdings.reduce(Decimal(0)) { $0 + $1.dayDelta.amount }
        let currentD = NSDecimalNumber(decimal: current).doubleValue
        let prevD = currentD - NSDecimalNumber(decimal: dayDelta).doubleValue
        let dayPct = prevD > 0 ? (currentD - prevD) / prevD * 100 : 0
        let investedD = NSDecimalNumber(decimal: invested).doubleValue
        let allPct = investedD > 0 ? (currentD - investedD) / investedD * 100 : 0
        let isUp = dayDelta >= 0

        return VStack(spacing: 12) {
            HStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Current")
                        .font(.caption).foregroundStyle(.secondary)
                    Text(Money(amount: current).formatted(locale: Locale(identifier: "en_IN")))
                        .font(.headline.weight(.bold)).monospacedDigit()
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Invested")
                        .font(.caption).foregroundStyle(.secondary)
                    Text(Money(amount: invested).formatted(locale: Locale(identifier: "en_IN")))
                        .font(.headline.weight(.bold)).monospacedDigit()
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    HStack(spacing: 2) {
                        Image(systemName: isUp ? "arrow.up" : "arrow.down").font(.caption2.weight(.bold))
                        Text(String(format: "%.1f%%", abs(dayPct))).font(.caption.weight(.semibold))
                    }.foregroundStyle(isUp ? FinColors.gain : FinColors.loss)
                    Text("All: \(String(format: "%.1f%%", abs(allPct)))").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
        }
    }

    private var disclaimerSection: some View {
        Section {
            Text("Values shown are for tracking only. FinVault does not execute trades.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .accessibilityAddTraits(.isStaticText)
        }
    }
}

struct HoldingRowView: View {
    let holding: Holding

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(holding.symbol)
                        .font(.subheadline.weight(.bold))
                    Text(holding.name)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(holding.currentValue.formatted(locale: Locale(identifier: "en_IN")))
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                    let isUp = holding.dayDelta.amount >= 0
                    HStack(spacing: 3) {
                        Image(systemName: isUp ? "arrow.up" : "arrow.down").font(.caption2.weight(.bold))
                        Text(String(format: "%.1f%%", abs(holding.dayDeltaPercent))).font(.caption2.weight(.semibold))
                    }.foregroundStyle(isUp ? FinColors.gain : FinColors.loss)
                }
            }
            Text("\(formattedQty(holding.quantity)) \(holding.quantityUnit) @ \(holding.currentPrice.formatted(locale: Locale(identifier: "en_IN")))")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(holding.name), current value \(holding.currentValue.formatted(locale: Locale(identifier: "en_IN"))), \(holding.dayDelta.amount >= 0 ? "up" : "down") \(String(format: "%.1f%%", abs(holding.dayDeltaPercent))) today")
    }

    private func formattedQty(_ qty: Double) -> String {
        qty.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(qty)) : String(format: "%.2f", qty)
    }
}
