import SwiftUI

struct AuditLogView: View {
    @Bindable var viewModel: AuditLogViewModel

    var body: some View {
        content
            .navigationTitle("Audit Log")
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Picker("Filter", selection: $viewModel.filter) {
                        ForEach(AuditLogViewModel.Filter.allCases, id: \.self) { f in
                            Text(f.rawValue).tag(f)
                        }
                    }
                    .pickerStyle(.menu)
                }
            }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView()
        case .empty:
            ContentUnavailableView(
                "No Activity",
                systemImage: "doc.text.magnifyingglass",
                description: Text("No audit events recorded yet.")
            )
        case .loaded(let events):
            let filtered = viewModel.filtered(events)
            if filtered.isEmpty {
                ContentUnavailableView(
                    "No Matching Events",
                    systemImage: "line.3.horizontal.decrease.circle",
                    description: Text("No events match the selected filter.")
                )
            } else {
                eventList(filtered)
            }
        case .error(let e):
            ErrorView(error: e, retry: { Task { await viewModel.onAppear() } })
        }
    }

    private func eventList(_ events: [AuditEvent]) -> some View {
        List {
            ForEach(groupedByDate(events), id: \.date) { group in
                Section(group.dateLabel) {
                    ForEach(group.events) { event in
                        AuditEventRow(event: event)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .accessibilityIdentifier("audit.log")
    }

    private struct DateGroup {
        let date: Date
        let dateLabel: String
        let events: [AuditEvent]
    }

    private func groupedByDate(_ events: [AuditEvent]) -> [DateGroup] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: events) { calendar.startOfDay(for: $0.timestamp) }
        return grouped.sorted { $0.key > $1.key }.map { key, values in
            DateGroup(
                date: key,
                dateLabel: key.formatted(.dateTime.day().month(.wide).year()),
                events: values.sorted { $0.timestamp > $1.timestamp }
            )
        }
    }
}

private struct AuditEventRow: View {
    let event: AuditEvent

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(iconColor.opacity(0.15))
                    .frame(width: 36, height: 36)
                Image(systemName: iconName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(iconColor)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(event.kind.displayTitle)
                    .font(.subheadline)
                    .fontWeight(.medium)
                if let detail = event.detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(event.timestamp.formatted(.dateTime.hour().minute().second()))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            Text(event.outcome.rawValue.capitalized)
                .font(.caption2.weight(.semibold))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(outcomeBg, in: Capsule())
                .foregroundStyle(outcomeText)
        }
        .padding(.vertical, 2)
    }

    private var iconName: String {
        switch event.kind {
        case .appLaunch:                    return "app.fill"
        case .attestationSucceeded:         return "checkmark.shield.fill"
        case .attestationDegraded:          return "exclamationmark.shield"
        case .biometricUnlockSucceeded:     return "faceid"
        case .biometricUnlockFailed:        return "faceid"
        case .biometricLockout:             return "lock.fill"
        case .keyRotated:                   return "key.fill"
        case .transferSubmitted,
             .transferSucceeded,
             .transferFailed:               return "arrow.left.arrow.right.circle.fill"
        case .logout:                       return "rectangle.portrait.and.arrow.right"
        case .wealthAccountLinked:          return "link"
        case .sipPaused, .sipResumed,
             .sipCancelled:                 return "repeat"
        case .goalDeleted:                  return "flag.slash"
        case .cardPANRevealed:              return "creditcard.viewfinder"
        case .autopayCreated,
             .autopayRevoked:              return "clock.arrow.circlepath"
        case .qrScanned:                    return "qrcode"
        case .upiPayment:                   return "indianrupeesign.circle.fill"
        case .collectRequest:               return "arrow.down.circle.fill"
        case .billPayment:                  return "doc.text.fill"
        case .rechargePurchase:             return "antenna.radiowaves.left.and.right"
        case .travelBooking:                return "airplane"
        case .beneficiaryAdd,
             .beneficiaryRemoved:          return "person.2.fill"
        case .aadhaarRevealed:             return "person.text.rectangle.fill"
        case .profileEdited,
             .addressEdited:              return "pencil"
        case .paymentLimitsChanged:        return "slider.horizontal.3"
        case .dataExportRequested:         return "square.and.arrow.up"
        case .accountDeletionRequested:    return "trash.fill"
        }
    }

    private var iconColor: Color {
        switch event.outcome {
        case .success: return FinColors.gain
        case .failure: return FinColors.loss
        case .info:    return FinColors.accent
        }
    }

    private var outcomeBg: Color {
        switch event.outcome {
        case .success: return FinColors.gain.opacity(0.15)
        case .failure: return FinColors.loss.opacity(0.15)
        case .info:    return FinColors.accent.opacity(0.15)
        }
    }

    private var outcomeText: Color { iconColor }
}

extension AuditEvent.Kind {
    var displayTitle: String {
        switch self {
        case .appLaunch:                  return "App Launch"
        case .attestationSucceeded:       return "Attestation Succeeded"
        case .attestationDegraded:        return "Attestation Degraded"
        case .biometricUnlockSucceeded:   return "Biometric Unlock"
        case .biometricUnlockFailed:      return "Biometric Unlock Failed"
        case .biometricLockout:           return "Biometric Lockout"
        case .keyRotated:                 return "Encryption Key Rotated"
        case .transferSubmitted:          return "Transfer Submitted"
        case .transferSucceeded:          return "Transfer Succeeded"
        case .transferFailed:             return "Transfer Failed"
        case .logout:                     return "Logout"
        case .wealthAccountLinked:        return "Wealth Account Linked"
        case .sipPaused:                  return "SIP Paused"
        case .sipResumed:                 return "SIP Resumed"
        case .sipCancelled:               return "SIP Cancelled"
        case .goalDeleted:                return "Goal Deleted"
        case .cardPANRevealed:            return "Card Number Revealed"
        case .autopayCreated:             return "Autopay Created"
        case .autopayRevoked:             return "Autopay Revoked"
        case .qrScanned:                  return "QR Code Scanned"
        case .upiPayment:                 return "UPI Payment"
        case .collectRequest:             return "Collect Request"
        case .billPayment:                return "Bill Payment"
        case .rechargePurchase:           return "Recharge"
        case .travelBooking:              return "Travel Booking"
        case .beneficiaryAdd:             return "Beneficiary Added"
        case .beneficiaryRemoved:         return "Beneficiary Removed"
        case .aadhaarRevealed:            return "Aadhaar Revealed"
        case .profileEdited:              return "Profile Updated"
        case .addressEdited:              return "Address Updated"
        case .paymentLimitsChanged:       return "Payment Limits Changed"
        case .dataExportRequested:        return "Data Export Requested"
        case .accountDeletionRequested:   return "Account Deletion Requested"
        }
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        AuditLogView(viewModel: AuditLogViewModel(
            auditLog: AppContainer(launchArguments: []).auditLogRepository
        ))
    }
}
#endif
