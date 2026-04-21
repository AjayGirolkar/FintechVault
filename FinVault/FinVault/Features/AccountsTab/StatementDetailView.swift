import SwiftUI

struct StatementDetailView: View {
    let statement: Statement

    @State private var isSharing = false

    var body: some View {
        List {
            Section {
                infoRow(label: "Account", value: statement.ownerName)
                infoRow(label: "Period start", value: statement.periodStart.formatted(date: .abbreviated, time: .omitted))
                infoRow(label: "Period end", value: statement.periodEnd.formatted(date: .abbreviated, time: .omitted))
                infoRow(
                    label: "Closing balance",
                    value: statement.closingBalance.formatted(locale: .init(identifier: "en_IN"))
                )
            } header: {
                SectionHeader(title: "Statement summary", trailing: nil)
            }

            Section {
                Button {
                    guard statement.isPDFAvailable else { return }
                    isSharing = true
                } label: {
                    HStack {
                        Label("Download PDF", systemImage: "arrow.down.doc.fill")
                            .foregroundStyle(statement.isPDFAvailable ? Color.accentColor : Color.secondary)
                        Spacer()
                        if !statement.isPDFAvailable {
                            Text("Not available")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
                .disabled(!statement.isPDFAvailable)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Statement")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isSharing) {
            ShareSheet(items: [pdfPlaceholder])
        }
    }

    private var pdfPlaceholder: URL {
        URL(string: "https://example.com/statement-\(statement.id).pdf") ?? URL(fileURLWithPath: "")
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.subheadline.weight(.medium))
        }
    }
}

private struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uvc: UIActivityViewController, context: Context) {}
}
