import SwiftUI

struct GoalEditorView: View {
    @Bindable var viewModel: GoalEditorViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section("Icon") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(viewModel.availableIcons, id: \.self) { iconName in
                            Button {
                                viewModel.icon = iconName
                            } label: {
                                Image(systemName: iconName)
                                    .font(.title3)
                                    .frame(width: 44, height: 44)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(viewModel.icon == iconName ? FinColors.accent : FinColors.surfaceElevated)
                                    )
                                    .foregroundStyle(viewModel.icon == iconName ? .white : .secondary)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Icon: \(iconName.replacingOccurrences(of: ".fill", with: ""))")
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            Section("Details") {
                TextField("Goal name", text: $viewModel.name)
                    .accessibilityLabel("Goal name")

                HStack {
                    Text("₹")
                        .foregroundStyle(.secondary)
                    TextField("Target amount", text: $viewModel.targetAmountText)
                        .keyboardType(.numberPad)
                        .accessibilityLabel("Target amount in rupees")
                }

                DatePicker("Target date", selection: $viewModel.targetDate, displayedComponents: [.date])

                HStack {
                    Text("₹")
                        .foregroundStyle(.secondary)
                    TextField("Monthly contribution (optional)", text: $viewModel.monthlyContributionText)
                        .keyboardType(.numberPad)
                        .accessibilityLabel("Monthly contribution in rupees")
                }
            }

            if let error = viewModel.validationError {
                Section {
                    Text(error)
                        .font(.subheadline)
                        .foregroundStyle(FinColors.loss)
                }
            }
        }
        .navigationTitle(viewModel.goalID == nil ? "New Goal" : "Edit Goal")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Save") {
                    Task { await viewModel.save() }
                }
                .fontWeight(.semibold)
                .disabled(viewModel.isSaving)
            }
        }
        .task { await viewModel.onAppear() }
    }
}
