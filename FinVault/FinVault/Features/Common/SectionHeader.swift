import SwiftUI

struct SectionHeader: View {
    let title: String
    var trailing: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.headline)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

#if DEBUG
#Preview {
    VStack(spacing: 20) {
        SectionHeader(title: "Accounts", trailing: "3")
        SectionHeader(title: "Recent activity")
    }
    .padding()
}
#endif
