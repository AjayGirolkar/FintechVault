import SwiftUI
import Charts

struct HoldingDetailView: View {
    @Bindable var viewModel: HoldingDetailViewModel

    var body: some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
            .refreshable { await viewModel.reload() }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView(message: "Loading…")
        case .loaded(let detail):
            loaded(detail)
        case .error(let error):
            ErrorView(error: error) { Task { await viewModel.reload() } }
        }
    }

    private func loaded(_ detail: HoldingDetail) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                priceHeader(detail.holding)
                priceChart(detail)
                holdingCard(detail.holding)
                pnlCard(detail.holding)
                linkedSIPsSection(detail.linkedSIPs)
                ctaRow
                disclaimerFooter
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
        }
        .navigationTitle(detail.holding.symbol)
    }

    private func priceHeader(_ holding: Holding) -> some View {
        let isUp = holding.dayDelta.amount >= 0
        return VStack(alignment: .leading, spacing: 6) {
            Text(holding.currentPrice.formatted(locale: Locale(identifier: "en_IN")))
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .monospacedDigit()
            HStack(spacing: 6) {
                Image(systemName: isUp ? "arrow.up" : "arrow.down")
                    .font(.caption.weight(.bold))
                Text(String(format: "%.1f%%", abs(holding.dayDeltaPercent)))
                    .font(.subheadline.weight(.semibold))
                Text(holding.dayDelta.formatted(locale: Locale(identifier: "en_IN")))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("today")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(isUp ? FinColors.gain : FinColors.loss)
        }
        .padding(.top, 8)
    }

    private func priceChart(_ detail: HoldingDetail) -> some View {
        VStack(spacing: 12) {
            periodPicker
            let filtered = viewModel.filteredHistory(detail.priceHistory)
            if filtered.isEmpty {
                EmptyStateView(title: "No price data", message: nil)
                    .frame(height: 160)
            } else {
                let isUp = detail.holding.dayDelta.amount >= 0
                Chart(filtered, id: \.date) { point in
                    AreaMark(x: .value("Date", point.date), y: .value("₹", point.price))
                        .foregroundStyle(LinearGradient(
                            colors: [(isUp ? FinColors.gain : FinColors.loss).opacity(0.2), .clear],
                            startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.catmullRom)
                    LineMark(x: .value("Date", point.date), y: .value("₹", point.price))
                        .foregroundStyle(isUp ? FinColors.gain : FinColors.loss)
                        .interpolationMethod(.catmullRom)
                }
                .chartXAxis(.hidden)
                .chartYAxis { AxisMarks(position: .trailing) }
                .frame(height: 160)
                .accessibilityHidden(true)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FinColors.surfaceElevated))
    }

    private var periodPicker: some View {
        HStack(spacing: 0) {
            ForEach(HoldingDetailViewModel.Period.allCases, id: \.self) { period in
                Button {
                    viewModel.selectedPeriod = period
                } label: {
                    Text(period.rawValue)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(viewModel.selectedPeriod == period
                            ? Capsule().fill(FinColors.accent)
                            : Capsule().fill(Color.clear))
                        .foregroundStyle(viewModel.selectedPeriod == period ? .white : .secondary)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func holdingCard(_ holding: Holding) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Your holding")
                .font(.headline)
                .padding(.bottom, 12)
            infoRow(label: "Quantity", value: "\(formattedQty(holding.quantity)) \(holding.quantityUnit)")
            Divider()
            infoRow(label: "Avg buy price", value: holding.averageBuyPrice.formatted(locale: Locale(identifier: "en_IN")))
            Divider()
            infoRow(label: "Invested", value: holding.investedValue.formatted(locale: Locale(identifier: "en_IN")))
            Divider()
            infoRow(label: "Current", value: holding.currentValue.formatted(locale: Locale(identifier: "en_IN")))
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FinColors.surfaceElevated))
    }

    private func pnlCard(_ holding: Holding) -> some View {
        let pnl = holding.currentValue - holding.investedValue
        let isUp = pnl.amount >= 0
        let pnlPct = NSDecimalNumber(decimal: holding.investedValue.amount).doubleValue > 0
            ? NSDecimalNumber(decimal: pnl.amount).doubleValue /
              NSDecimalNumber(decimal: holding.investedValue.amount).doubleValue * 100
            : 0
        return HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("P&L")
                    .font(.headline)
                HStack(spacing: 6) {
                    Image(systemName: isUp ? "arrow.up.right" : "arrow.down.right")
                        .font(.title3.weight(.bold))
                    Text(pnl.formatted(locale: Locale(identifier: "en_IN")))
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                    Text(String(format: "(%.1f%%)", pnlPct))
                        .font(.subheadline)
                }
                .foregroundStyle(isUp ? FinColors.gain : FinColors.loss)
            }
            Spacer()
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill((isUp ? FinColors.gain : FinColors.loss).opacity(0.08)))
    }

    private func linkedSIPsSection(_ sips: [SIP]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Linked SIPs")
                .font(.headline)
            if sips.isEmpty {
                Text("None — you bought this directly")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(sips) { sip in
                    SIPRowView(sip: sip, masked: false)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FinColors.surfaceElevated))
    }

    private var ctaRow: some View {
        HStack(spacing: 12) {
            Button {
            } label: {
                Text("Invest more")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(FinColors.accent))
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens partner app")

            Button {
            } label: {
                Text("Set alert")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(FinColors.surfaceElevated))
                    .foregroundStyle(.primary)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Coming soon")
        }
    }

    private var disclaimerFooter: some View {
        Text("Values shown are for tracking only. FinVault does not execute trades.")
            .font(.caption2)
            .foregroundStyle(.tertiary)
            .accessibilityAddTraits(.isStaticText)
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
        }
        .padding(.vertical, 8)
    }

    private func formattedQty(_ qty: Double) -> String {
        qty.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(qty)) : String(format: "%.4f", qty)
    }
}

private struct SIPRowView: View {
    let sip: SIP
    let masked: Bool

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(sip.fundName).font(.subheadline.weight(.semibold)).lineLimit(1)
                Text("\(masked ? "₹••••" : sip.monthlyAmount.formatted(locale: Locale(identifier: "en_IN")))/mo · \(sip.status.displayLabel)")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Circle().fill(sip.isActive ? FinColors.gain : Color.orange).frame(width: 8, height: 8)
        }
        .padding(.vertical, 4)
    }
}
