import SwiftUI
import LocalAuthentication

struct SettingsView: View {
    @Bindable var viewModel: SettingsViewModel
    @State private var shareItem: ShareItem?
    @Environment(UserPreferences.self) private var preferences

    var body: some View {
        content
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.onAppear() }
            .accessibilityIdentifier("settings.view")
            .sheet(item: $shareItem) { item in
                ShareSheet(items: [item.url])
            }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView()
        case .error(let error):
            ErrorView(error: error) { Task { await viewModel.onAppear() } }
        case .loaded(let biometry, let audit, let attestation):
            loaded(biometry: biometry, audit: audit, attestation: attestation)
        }
    }

    @ViewBuilder
    private func loaded(biometry: BiometricAvailability, audit: [AuditEvent], attestation: AttestationResult) -> some View {
        Form {
            Section("Security") {
                HStack {
                    Label("Biometrics", systemImage: biometrySymbol(for: biometry))
                    Spacer()
                    Text(biometryLabel(for: biometry))
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Label("Device attestation", systemImage: "shield.checkered")
                    Spacer()
                    Text(attestationLabel(attestation))
                        .foregroundStyle(.secondary)
                }

                Toggle(isOn: Binding(get: { preferences.hideAmounts }, set: { preferences.hideAmounts = $0 })) {
                    Label("Hide amounts", systemImage: "eye.slash")
                }
                .accessibilityIdentifier("settings.hideAmounts")
            }

            Section {
                Button {
                    Task { await viewModel.rotate() }
                } label: {
                    HStack {
                        Label("Rotate encryption key", systemImage: "key.horizontal")
                        Spacer()
                        if viewModel.rotating { ProgressView() }
                    }
                }
                .disabled(viewModel.rotating)
                .accessibilityIdentifier("settings.rotateKey")

                if let message = viewModel.rotationMessage {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } footer: {
                Text("Re-encrypts all persisted records with a fresh AES-GCM key and records a key-rotation event in the audit log.")
            }

            Section("Audit log (last \(audit.count))") {
                if audit.isEmpty {
                    Text("No events yet.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(audit) { event in
                        AuditRow(event: event)
                    }
                }
                Button {
                    if let url = viewModel.exportAudit() {
                        shareItem = ShareItem(url: url)
                    }
                } label: {
                    Label("Export as CSV", systemImage: "square.and.arrow.up")
                }
                .accessibilityIdentifier("settings.exportAudit")
            }

            Section {
                Button(role: .destructive, action: viewModel.logout) {
                    Label("Lock & log out", systemImage: "lock.fill")
                }
                .accessibilityIdentifier("settings.logout")
            }
        }
    }

    private func biometrySymbol(for availability: BiometricAvailability) -> String {
        switch availability {
        case .available(let type):
            switch type {
            case .faceID:  return "faceid"
            case .touchID: return "touchid"
            case .opticID: return "opticid"
            default:       return "lock.fill"
            }
        default: return "lock.slash"
        }
    }

    private func biometryLabel(for availability: BiometricAvailability) -> String {
        switch availability {
        case .available(let type):
            switch type {
            case .faceID:  return "Face ID"
            case .touchID: return "Touch ID"
            case .opticID: return "Optic ID"
            default:        return "Biometrics"
            }
        case .notEnrolled:  return "Not enrolled"
        case .lockedOut:    return "Locked out"
        case .notAvailable: return "Unavailable"
        }
    }

    private func attestationLabel(_ result: AttestationResult) -> String {
        switch result {
        case .attested:          return "Attested"
        case .degraded:          return "Degraded"
        }
    }
}

private struct AuditRow: View {
    let event: AuditEvent

    var body: some View {
        HStack(alignment: .top) {
            Image(systemName: symbol)
                .foregroundStyle(color)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.medium))
                Text(event.timestamp, format: .dateTime.month().day().hour().minute())
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let detail = event.detail {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var color: Color {
        switch event.outcome {
        case .success: return FinColors.gain
        case .failure: return FinColors.loss
        case .info:    return FinColors.accent
        }
    }

    private var symbol: String {
        switch event.outcome {
        case .success: return "checkmark.circle.fill"
        case .failure: return "xmark.octagon.fill"
        case .info:    return "info.circle.fill"
        }
    }

    private var title: String {
        switch event.kind {
        case .appLaunch:                   return "App launch"
        case .attestationSucceeded:        return "Attestation succeeded"
        case .attestationDegraded:         return "Attestation degraded"
        case .biometricUnlockSucceeded:    return "Unlock succeeded"
        case .biometricUnlockFailed:       return "Unlock failed"
        case .biometricLockout:            return "Biometric lockout"
        case .keyRotated:                   return "Encryption key rotated"
        case .transferSubmitted:           return "Transfer submitted"
        case .transferSucceeded:           return "Transfer succeeded"
        case .transferFailed:              return "Transfer failed"
        case .logout:                       return "Logout"
        case .wealthAccountLinked:         return "Wealth account linked"
        case .sipPaused:                   return "SIP paused"
        case .sipResumed:                  return "SIP resumed"
        case .sipCancelled:                return "SIP cancelled"
        case .goalDeleted:                 return "Goal deleted"
        case .cardPANRevealed:             return "Card PAN revealed"
        case .autopayCreated:              return "Autopay created"
        case .autopayRevoked:              return "Autopay revoked"
        case .qrScanned:                   return "QR scanned"
        case .upiPayment:                  return "UPI payment"
        case .collectRequest:              return "Collect request"
        case .billPayment:                 return "Bill payment"
        case .rechargePurchase:            return "Recharge"
        case .travelBooking:               return "Travel booking"
        case .beneficiaryAdd:              return "Beneficiary added"
        case .beneficiaryRemoved:          return "Beneficiary removed"
        case .aadhaarRevealed:             return "Aadhaar revealed"
        case .profileEdited:               return "Profile updated"
        case .addressEdited:               return "Address updated"
        case .paymentLimitsChanged:        return "Payment limits changed"
        case .dataExportRequested:         return "Data export requested"
        case .accountDeletionRequested:    return "Account deletion requested"
        }
    }
}

struct ShareItem: Identifiable, Hashable {
    let url: URL
    var id: String { url.absoluteString }
}

private struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

#if DEBUG
#Preview {
    NavigationStack {
        SettingsView(viewModel: SettingsViewModel(
            unlock: PreviewUnlockUseCase(),
            rotateKey: PreviewRotateKeyUseCase(),
            auditLog: PreviewAuditLogRepository(),
            appAttest: StubAppAttestService(result: .attested),
            onLogout: {}
        ))
    }
    .environment(UserPreferences())
}
#endif
