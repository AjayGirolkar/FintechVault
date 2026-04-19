import SwiftUI

struct SplashView: View {
    let onReady: () -> Void

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.accentColor, Color.accentColor.opacity(0.55)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 16) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 72, weight: .bold))
                    .foregroundStyle(.white)
                Text("FinVault")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .foregroundStyle(.white)
                Text("Your money, locked down.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
        .accessibilityIdentifier("splash.view")
        .task {
            try? await Task.sleep(for: .milliseconds(600))
            onReady()
        }
    }
}

#Preview {
    SplashView(onReady: {})
}
