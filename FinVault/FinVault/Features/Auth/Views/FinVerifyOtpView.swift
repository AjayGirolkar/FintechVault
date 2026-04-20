//
//  FinVerifyOtpView.swift
//  ReferenceiOSProject
//
//  Created by Ajay Girolkar on 02/10/26.
//

import SwiftUI

struct FinVerifyOtpView: View {
    @StateObject var viewModel: FinOtpVerifyViewModel
    let email: String
    let phoneNumber: String
    let channel: OtpChannel
    let verificationID: String?
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(spacing: FinSpacing.lg) {
                VStack(spacing: FinSpacing.sm) {
                    Image(systemName: "checkmark.shield")
                        .font(.system(size: 42))
                        .foregroundColor(FinColors.textPrimary)

                    Text("Verify")
                        .font(FinTypography.sectionTitle())

                    if channel == .sms {
                        Text("Enter the 6 digit OTP sent to")
                            .font(FinTypography.caption())
                            .foregroundColor(FinColors.textSecondary)

                        Text(phoneNumber)
                            .font(FinTypography.caption())
                            .foregroundColor(FinColors.textPrimary)
                    } else {
                        Text("Tap the link sent to")
                            .font(FinTypography.caption())
                            .foregroundColor(FinColors.textSecondary)

                        Text(email)
                            .font(FinTypography.caption())
                            .foregroundColor(FinColors.textPrimary)
                    }
                }

                if channel == .sms {
                    TextField("123456", text: $viewModel.code)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.center)
                        .font(.system(size: 22, weight: .semibold))
                        .padding(FinSpacing.md)
                        .background(FinColors.card)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                } else {
                    Text("We sent a secure sign-in link to your email.")
                        .font(FinTypography.caption())
                        .foregroundColor(FinColors.textSecondary)
                }

                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(FinTypography.caption())
                        .foregroundColor(FinColors.danger)
                }

                if let success = viewModel.successMessage {
                    Text(success)
                        .font(FinTypography.caption())
                        .foregroundColor(FinColors.textPrimary)
                }

                if channel == .sms {
                    FinPrimaryButton(title: viewModel.isLoading ? "Verifying..." : "Verify") {
                        if let verificationID {
                            Task { await viewModel.verifySms(verificationID: verificationID) }
                        }
                    }
                    .disabled(viewModel.isLoading)
                } else {
                    FinPrimaryButton(title: "Open Mail App") {
                        if let mailURL = URL(string: "mailto:") {
                            openURL(mailURL)
                        }
                    }
                }

                if channel == .sms {
                    Button("Resend OTP (00:\(String(format: "%02d", viewModel.timeRemaining)))") {
                        viewModel.startTimer()
                    }
                    .font(FinTypography.caption())
                    .foregroundColor(FinColors.textSecondary)
                }

                Spacer(minLength: FinSpacing.xl)
            }
            .padding(FinSpacing.lg)
        }
        .background(FinColors.background)
        .onAppear {
            if channel == .sms {
                viewModel.startTimer()
            }
        }
        .navigationTitle("Verify")
    }
}
