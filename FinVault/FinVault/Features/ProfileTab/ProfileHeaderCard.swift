import SwiftUI

struct ProfileHeaderCard: View {
    let profile: UserProfile

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(FinColors.accent.opacity(0.15))
                    .frame(width: 72, height: 72)
                Text(initials)
                    .font(.title.weight(.semibold))
                    .foregroundStyle(FinColors.accent)
            }
            VStack(spacing: 4) {
                Text(profile.fullName)
                    .font(.title3.weight(.semibold))
                if profile.displayName != profile.fullName {
                    Text("@\(profile.displayName)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 8) {
                Label(profile.primaryUPIID, systemImage: "indianrupeesign.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                kycBadge
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .padding(.horizontal, 16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(FinColors.surfaceElevated)
        )
    }

    @ViewBuilder
    private var kycBadge: some View {
        Text(profile.kycStatus.displayTitle)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(kycColor.opacity(0.18)))
            .foregroundStyle(kycColor)
    }

    private var initials: String {
        let parts = profile.fullName.split(separator: " ")
        let f = parts.first.flatMap { $0.first }.map(String.init) ?? ""
        let l = parts.dropFirst().last.flatMap { $0.first }.map(String.init) ?? ""
        return (f + l).uppercased()
    }

    private var kycColor: Color {
        switch profile.kycStatus {
        case .full:     return FinColors.gain
        case .minimum:  return Color(hue: 0.13, saturation: 0.85, brightness: 0.78)
        case .pending:  return FinColors.warning
        case .rejected: return FinColors.loss
        }
    }
}

#if DEBUG
#Preview {
    ProfileHeaderCard(profile: MockUserProfileRepository.seedProfile())
        .padding()
        .background(Color(.systemGroupedBackground))
}
#endif
