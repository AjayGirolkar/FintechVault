import SwiftUI

struct OnboardingView: View {
    @Bindable var viewModel: OnboardingViewModel

    var body: some View {
        TabView(selection: $viewModel.pageIndex) {
            ForEach(Array(OnboardingViewModel.pages.enumerated()), id: \.offset) { index, page in
                OnboardingPageView(page: page)
                    .tag(index)
            }
        }
        .tabViewStyle(.page)
        .indexViewStyle(.page(backgroundDisplayMode: .always))
        .overlay(alignment: .bottom) { footer }
        .background(Color(.systemBackground).ignoresSafeArea())
        .accessibilityIdentifier("onboarding.view")
    }

    @ViewBuilder private var footer: some View {
        VStack(spacing: 12) {
            Button(action: viewModel.advance) {
                Text(viewModel.isLastPage ? "Get started" : "Next")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .accessibilityIdentifier("onboarding.cta")

            if !viewModel.isLastPage {
                Button("Skip", action: viewModel.skip)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("onboarding.skip")
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 44)
    }
}

private struct OnboardingPageView: View {
    let page: OnboardingViewModel.Page

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: page.symbol)
                .font(.system(size: 84, weight: .semibold))
                .foregroundStyle(.tint)
            Text(page.title)
                .font(.system(.title, design: .rounded, weight: .bold))
                .multilineTextAlignment(.center)
            Text(page.body)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 24)
    }
}

#if DEBUG
#Preview {
    OnboardingView(viewModel: OnboardingViewModel(onComplete: {}))
}
#endif
