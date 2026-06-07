import SwiftUI
import OSLog

struct LinkAccountSheet: View {
    let kind: WealthSheet.LinkKind
    let biometric: any BiometricAuthenticating
    let auditLog: any AuditLogRepositorying
    let onDismiss: () -> Void

    @State private var step: Step = .input
    @State private var idText: String = ""
    @State private var isLinking: Bool = false
    @State private var error: String?

    enum Step { case input, success }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Link \(kind.displayName)")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Cancel") { onDismiss() }
                    }
                }
        }
    }

    @ViewBuilder private var content: some View {
        switch step {
        case .input:
            inputView
        case .success:
            successView
        }
    }

    private var inputView: some View {
        VStack(spacing: 24) {
            Image(systemName: kind.systemImage)
                .font(.system(size: 52))
                .foregroundStyle(.tint)
                .padding(.top, 20)

            VStack(spacing: 8) {
                Text("Link your \(kind.displayName)")
                    .font(.title2.weight(.bold))
                Text("Enter your \(kind.idLabel) to securely link this account. Only the last 4 digits are stored.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(kind.idLabel)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                TextField(kind.idLabel, text: $idText)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(.numberPad)
                    .accessibilityLabel(kind.idLabel)
            }
            .padding(.horizontal, 24)

            if let error {
                Text(error)
                    .font(.subheadline)
                    .foregroundStyle(FinColors.loss)
            }

            Spacer()

            Button {
                Task { await link() }
            } label: {
                HStack {
                    Image(systemName: "faceid")
                    Text("Confirm with Face ID")
                        .font(.subheadline.weight(.semibold))
                    if isLinking { Spacer(); ProgressView().tint(.white) }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(FinColors.accent))
                .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 24)
            .disabled(idText.count < 4 || isLinking)

            Text("FinVault does not store your full \(kind.idLabel). This is a mock consent flow.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
        }
        .accessibilityIdentifier("linkAccount.\(kind.rawValue)")
    }

    private var successView: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(FinColors.gain)
            VStack(spacing: 8) {
                Text("\(kind.displayName) linked!")
                    .font(.title2.weight(.bold))
                Text("Your \(kind.displayName) account ending in ···\(idText.suffix(4)) has been linked for tracking.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            Spacer()
            Button("Done") { onDismiss() }
                .buttonStyle(.borderedProminent)
                .padding(.bottom, 30)
        }
    }

    private func link() async {
        error = nil
        isLinking = true
        defer { isLinking = false }
        do {
            try await biometric.authenticate(reason: "Link your \(kind.displayName) account")
            try? await auditLog.append(AuditEvent(
                id: UUID(), timestamp: Date(), kind: .wealthAccountLinked,
                outcome: .success, detail: kind.rawValue
            ))
            withAnimation { step = .success }
        } catch {
            if let ve = error as? VaultError {
                self.error = ve.errorDescription
            } else {
                self.error = "Linking cancelled"
            }
        }
    }
}
