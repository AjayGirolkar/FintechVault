import SwiftUI

struct FinOtpRequestView: View {
    @Bindable var viewModel: FinOtpRequestViewModel
    private let verifyViewModel: FinOtpVerifyViewModel
    @State private var showVerify = false

    init(viewModel: FinOtpRequestViewModel, verifyViewModel: FinOtpVerifyViewModel) {
        self.viewModel = viewModel
        self.verifyViewModel = verifyViewModel
    }

    var body: some View {
        ScrollView {
            VStack(spacing: FinSpacing.lg) {
                VStack(spacing: FinSpacing.sm) {
                    Image(systemName: "lock.rectangle")
                        .font(.system(size: 42))
                        .foregroundStyle(FinColors.textPrimary)

                    Text("OTP Login")
                        .font(FinTypography.sectionTitle())

                    Text("Choose SMS or Email link for verification.")
                        .font(FinTypography.body())
                        .foregroundStyle(FinColors.textSecondary)
                        .multilineTextAlignment(.center)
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
                        .foregroundStyle(FinColors.danger)
                }

                FinPrimaryButton(
                    title: viewModel.isLoading ? "Sending..." : (viewModel.channel == .sms ? "Send SMS Code" : "Send Email Link")
                ) {
                    Task {
                        if await viewModel.sendOtp() {
                            showVerify = true
                        }
                    }
                }
                .disabled(viewModel.isLoading)

                Spacer(minLength: FinSpacing.xl)
            }
            .padding(FinSpacing.lg)
        }
        .background(FinColors.background)
        .navigationTitle("OTP")
        .navigationDestination(isPresented: $showVerify) {
            FinVerifyOtpView(
                viewModel: verifyViewModel,
                email: viewModel.email,
                phoneNumber: viewModel.phoneNumber,
                channel: viewModel.channel,
                verificationID: viewModel.verificationID
            )
        }
    }
}
