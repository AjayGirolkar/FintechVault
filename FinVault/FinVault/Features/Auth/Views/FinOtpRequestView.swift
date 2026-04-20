//
//  FinOtpRequestView.swift
//  ReferenceiOSProject
//
//  Created by Ajay Girolkar on 02/10/26.
//

import SwiftUI

struct FinOtpRequestView: View {
    @StateObject var viewModel: FinOtpRequestViewModel
    let context: AuthSessionStore.PendingOtpContext?

    @State private var showVerify: Bool = false

    init(viewModel: FinOtpRequestViewModel, context: AuthSessionStore.PendingOtpContext? = nil) {
        _viewModel = StateObject(wrappedValue: viewModel)
        self.context = context
    }

    var body: some View {
        ScrollView {
            VStack(spacing: FinSpacing.lg) {
                VStack(spacing: FinSpacing.sm) {
                    Image(systemName: "lock.rectangle")
                        .font(.system(size: 42))
                        .foregroundColor(FinColors.textPrimary)

                    Text("OTP Login")
                        .font(FinTypography.sectionTitle())

                    Text("Choose SMS or Email link for verification.")
                        .font(FinTypography.body())
                        .foregroundColor(FinColors.textSecondary)
                }

                Picker("Channel", selection: $viewModel.channel) {
                    Text("SMS").tag(OtpChannel.sms)
                    Text("Email").tag(OtpChannel.email)
                }
                .pickerStyle(.segmented)

                if viewModel.channel == .sms {
                    FinTextField(title: "Phone Number (+1...)", text: $viewModel.phoneNumber)
                } else {
                    FinTextField(title: "Email Address", text: $viewModel.email)
                }

                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(FinTypography.caption())
                        .foregroundColor(FinColors.danger)
                }

                FinPrimaryButton(title: viewModel.isLoading ? "Sending..." : (viewModel.channel == .sms ? "Send SMS Code" : "Send Email Link")) {
                    Task {
                        if await viewModel.sendOtp() {
                            showVerify = true
                        }
                    }
                }
                .disabled(viewModel.isLoading)

                NavigationLink(isActive: $showVerify) {
                    FinVerifyOtpView(
                        viewModel: AuthViewModelFactory(container: AppContainer.shared).makeOtpVerify(),
                        email: viewModel.email,
                        phoneNumber: viewModel.phoneNumber,
                        channel: viewModel.channel,
                        verificationID: viewModel.verificationID
                    )
                } label: {
                    EmptyView()
                }

                Spacer(minLength: FinSpacing.xl)
            }
            .padding(FinSpacing.lg)
        }
        .background(FinColors.background)
        .navigationTitle("OTP")
        .onAppear {
            viewModel.pendingContext = context
        }
    }
}
