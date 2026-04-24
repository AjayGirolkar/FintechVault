import SwiftUI

struct LegalLicencesView: View {
    var body: some View {
        List {
            Section {
                ForEach(Self.licences, id: \.name) { licence in
                    LicenceRow(licence: licence)
                }
            } header: {
                Text("Open Source Components")
            } footer: {
                Text("FinVault uses no third-party runtime dependencies. The components listed are Apple frameworks distributed under their respective licences.")
                    .font(.caption)
                    .padding(.top, 4)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Open Source Licences")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("legal.licences")
    }

    struct Licence {
        let name: String
        let version: String
        let licenceType: String
        let copyright: String
        let url: String
    }

    private static let licences: [Licence] = [
        .init(name: "Swift",
              version: "5.10",
              licenceType: "Apache License 2.0",
              copyright: "Copyright © 2014 Apple Inc. and the Swift project authors",
              url: "https://swift.org"),
        .init(name: "SwiftUI",
              version: "iOS 17+",
              licenceType: "Apple SDK License",
              copyright: "Copyright © 2019 Apple Inc.",
              url: "https://developer.apple.com/xcode/swiftui/"),
        .init(name: "CryptoKit",
              version: "iOS 13+",
              licenceType: "Apple SDK License",
              copyright: "Copyright © 2019 Apple Inc.",
              url: "https://developer.apple.com/documentation/cryptokit"),
        .init(name: "Swift Charts",
              version: "iOS 16+",
              licenceType: "Apple SDK License",
              copyright: "Copyright © 2022 Apple Inc.",
              url: "https://developer.apple.com/documentation/charts"),
        .init(name: "SwiftData",
              version: "iOS 17+",
              licenceType: "Apple SDK License",
              copyright: "Copyright © 2023 Apple Inc.",
              url: "https://developer.apple.com/documentation/swiftdata"),
        .init(name: "DeviceCheck",
              version: "iOS 11+",
              licenceType: "Apple SDK License",
              copyright: "Copyright © 2017 Apple Inc.",
              url: "https://developer.apple.com/documentation/devicecheck"),
        .init(name: "LocalAuthentication",
              version: "iOS 8+",
              licenceType: "Apple SDK License",
              copyright: "Copyright © 2014 Apple Inc.",
              url: "https://developer.apple.com/documentation/localauthentication"),
        .init(name: "os.Logger",
              version: "iOS 14+",
              licenceType: "Apple SDK License",
              copyright: "Copyright © 2020 Apple Inc.",
              url: "https://developer.apple.com/documentation/os/logger"),
    ]
}

private struct LicenceRow: View {
    let licence: LegalLicencesView.Licence
    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { isExpanded.toggle() }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(licence.name)
                            .fontWeight(.medium)
                            .foregroundStyle(.primary)
                        Text("\(licence.version) · \(licence.licenceType)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
            .buttonStyle(.plain)

            if isExpanded {
                VStack(alignment: .leading, spacing: 4) {
                    Text(licence.copyright)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(licence.url)
                        .font(.caption.monospaced())
                        .foregroundStyle(.tertiary)
                }
                .padding(.top, 6)
                .padding(.bottom, 4)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }
}

#if DEBUG
#Preview {
    NavigationStack { LegalLicencesView() }
}
#endif
