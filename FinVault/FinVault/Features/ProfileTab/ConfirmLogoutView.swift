import SwiftUI

struct ConfirmLogoutView: View {
    let onLogout: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 28) {
            Capsule()
                .fill(Color(.systemGray4))
                .frame(width: 36, height: 4)
                .padding(.top, 12)

            Image(systemName: "rectangle.portrait.and.arrow.right")
                .font(.system(size: 48))
                .foregroundStyle(.primary)
                .padding(.top, 8)

            VStack(spacing: 8) {
                Text("Log out of FinVault?")
                    .font(.title3.bold())
                Text("You'll need to authenticate again to access your account.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 12) {
                Button(role: .destructive) {
                    onLogout()
                } label: {
                    Text("Log Out")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(FinColors.loss, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .foregroundStyle(.white)
                }

                Button("Cancel") { onDismiss() }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(.horizontal, 28)
        .accessibilityIdentifier("sheet.confirmLogout")
    }
}

#if DEBUG
#Preview {
    ConfirmLogoutView(onLogout: {}, onDismiss: {})
        .presentationDetents([.medium])
}
#endif
