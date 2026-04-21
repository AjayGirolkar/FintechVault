import SwiftUI

struct BillManagementView: View {
    @Bindable var viewModel: BillManagementViewModel

    var body: some View {
        content
            .navigationTitle("Manage Bills")
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
            .refreshable { await viewModel.reload() }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView()
        case .error(let error):
            ErrorView(error: error) { Task { await viewModel.reload() } }
        case .loaded(let bills, let mandates):
            loaded(bills: bills, mandates: mandates)
        }
    }

    private func loaded(bills: [SavedBill], mandates: [AutopayMandate]) -> some View {
        List {
            calendarSection(bills: bills)
            upcomingSection(bills: bills, mandates: mandates)
            savedSection(bills: bills, mandates: mandates)
            addBillerSection
        }
        .listStyle(.insetGrouped)
    }

    // MARK: – Calendar strip

    private func calendarSection(bills: [SavedBill]) -> some View {
        Section {
            CalendarStrip(
                selectedDate: viewModel.selectedCalendarDate,
                dueDates: viewModel.datesWithDueBills(in: bills),
                onSelect: { viewModel.selectDate($0) }
            )
            .listRowInsets(EdgeInsets(top: 10, leading: 0, bottom: 10, trailing: 0))
        }
    }

    // MARK: – Upcoming bills

    private func upcomingSection(bills: [SavedBill], mandates: [AutopayMandate]) -> some View {
        Section {
            let dueTodayOrSoon = bills.filter { $0.dueDate >= Date() }
                .sorted { $0.dueDate < $1.dueDate }
                .prefix(5)

            if dueTodayOrSoon.isEmpty {
                Text("No upcoming bills")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 8)
            } else {
                ForEach(dueTodayOrSoon) { bill in
                    Button { viewModel.selectBill(bill.id) } label: {
                        UpcomingBillRow(
                            bill: bill,
                            mandate: viewModel.mandate(for: bill.id, from: mandates)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        } header: {
            SectionHeader(title: "Upcoming", trailing: nil)
        }
    }

    // MARK: – Saved bills

    private func savedSection(bills: [SavedBill], mandates: [AutopayMandate]) -> some View {
        Section {
            if bills.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    Text("No saved billers")
                        .font(.subheadline.weight(.semibold))
                    Text("Add a biller to track and pay bills")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            } else {
                ForEach(bills) { bill in
                    Button { viewModel.selectBill(bill.id) } label: {
                        SavedBillRow(
                            bill: bill,
                            hasAutopay: viewModel.mandate(for: bill.id, from: mandates) != nil
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        } header: {
            SectionHeader(title: "Saved billers", trailing: bills.isEmpty ? nil : "\(bills.count)")
        }
    }

    // MARK: – Add biller

    private var addBillerSection: some View {
        Section {
            Button { viewModel.addBiller() } label: {
                Label("Add a biller", systemImage: "plus.circle.fill")
                    .font(.body.weight(.medium))
                    .foregroundStyle(.tint)
            }
        }
    }
}

// MARK: – Calendar strip

private struct CalendarStrip: View {
    let selectedDate: Date
    let dueDates: Set<Date>
    let onSelect: (Date) -> Void

    private let calendar = Calendar.current
    private var stripDates: [Date] {
        let today = calendar.startOfDay(for: Date())
        return (-3..<18).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: today)
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(stripDates, id: \.self) { date in
                        DateCell(
                            date: date,
                            isSelected: calendar.isDate(date, inSameDayAs: selectedDate),
                            hasDot: dueDates.contains(calendar.startOfDay(for: date))
                        )
                        .onTapGesture { onSelect(date) }
                        .id(date)
                    }
                }
                .padding(.horizontal, 16)
            }
            .onAppear {
                proxy.scrollTo(calendar.startOfDay(for: Date()), anchor: .center)
            }
        }
    }
}

private struct DateCell: View {
    let date: Date
    let isSelected: Bool
    let hasDot: Bool

    private let calendar = Calendar.current

    var body: some View {
        VStack(spacing: 4) {
            Text(date, format: .dateTime.weekday(.narrow))
                .font(.caption2.weight(.medium))
                .foregroundStyle(isSelected ? .white : .secondary)

            Text(date, format: .dateTime.day())
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isSelected ? .white : (calendar.isDateInToday(date) ? .accentColor : .primary))

            Circle()
                .fill(hasDot ? (isSelected ? Color.white : Color.accentColor) : Color.clear)
                .frame(width: 5, height: 5)
        }
        .frame(width: 38, height: 58)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isSelected ? Color.accentColor : Color.clear)
        )
        .accessibilityLabel("\(date.formatted(date: .abbreviated, time: .omitted))\(hasDot ? ", bill due" : "")")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: – Row components

private struct UpcomingBillRow: View {
    let bill: SavedBill
    let mandate: AutopayMandate?

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(.tertiarySystemBackground))
                .frame(width: 38, height: 38)
                .overlay(
                    Image(systemName: billerIcon)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.secondary)
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(bill.nickname ?? bill.billerName)
                    .font(.subheadline.weight(.semibold))
                HStack(spacing: 4) {
                    Text("Due \(bill.dueDate, format: .dateTime.day().month())")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let mandate {
                        Text("•")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                        Label("Autopay on (max \(mandate.maxAmount.formatted(locale: .init(identifier: "en_IN"))))", systemImage: "repeat.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.tint)
                            .lineLimit(1)
                    } else {
                        Text("•")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                        Text("Autopay: off")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Spacer()
            Text(bill.amountDue.formatted(locale: .init(identifier: "en_IN")))
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
        }
        .padding(.vertical, 2)
    }

    private var billerIcon: String {
        let name = (bill.nickname ?? bill.billerName).lowercased()
        if name.contains("electric") || name.contains("bescom") || name.contains("torrent") { return "bolt.fill" }
        if name.contains("water") || name.contains("bwssb") { return "drop.fill" }
        if name.contains("gas") || name.contains("igl") { return "flame.fill" }
        if name.contains("mobile") || name.contains("airtel") || name.contains("jio") { return "antenna.radiowaves.left.and.right" }
        if name.contains("internet") || name.contains("broadband") { return "wifi" }
        if name.contains("tv") || name.contains("tata sky") || name.contains("dish") { return "tv.fill" }
        if name.contains("credit") || name.contains("card") { return "creditcard.fill" }
        return "doc.text.fill"
    }
}

private struct SavedBillRow: View {
    let bill: SavedBill
    let hasAutopay: Bool

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(.tertiarySystemBackground))
                .frame(width: 38, height: 38)
                .overlay(
                    Image(systemName: "doc.text.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.secondary)
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(bill.billerName)
                    .font(.subheadline.weight(.semibold))
                if let nick = bill.nickname {
                    Text(nick)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if hasAutopay {
                Image(systemName: "repeat.circle.fill")
                    .foregroundStyle(.tint)
                    .font(.subheadline)
            }
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 2)
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        BillManagementView(viewModel: BillManagementViewModel(
            billersRepository: MockBillersRepository(),
            mandatesRepository: MockMandatesRepository()
        ))
    }
}
#endif
