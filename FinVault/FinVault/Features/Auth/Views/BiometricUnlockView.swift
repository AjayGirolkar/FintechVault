//
//  BiometricUnlockView.swift
//  ReferenceiOSProject
//
//  Created by Ajay Girolkar on 02/10/26.
//

import SwiftUI

struct BiometricUnlockView: View {
    @StateObject var viewModel: BiometricUnlockViewModel
    let onUnlock: () -> Void

    var body: some View {
        VStack(spacing: FinSpacing.lg) {
            Image(systemName: "faceid")
                .font(.system(size: 48))
                .foregroundColor(FinColors.accent)

            Text("Unlock with Face ID")
                .font(FinTypography.sectionTitle())

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(FinTypography.caption())
                    .foregroundColor(FinColors.danger)
            }

            FinPrimaryButton(title: "Unlock") {
                Task {
                    await viewModel.unlock()
                    if viewModel.isUnlocked {
                        onUnlock()
                    }
                }
            }
            .disabled(!viewModel.isAvailable)
        }
        .padding(FinSpacing.lg)
    }
}
