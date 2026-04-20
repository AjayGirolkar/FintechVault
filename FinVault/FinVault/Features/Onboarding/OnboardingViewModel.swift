import Observation

@Observable
@MainActor
final class OnboardingViewModel {
    struct Page: Sendable, Equatable {
        let title: String
        let body: String
        let symbol: String
    }

    static let pages: [Page] = [
        .init(
            title: "Bank-grade security, always on",
            body: "Face ID, Secure Enclave, and device attestation guard every session.",
            symbol: "faceid"
        ),
        .init(
            title: "Every record, encrypted at rest",
            body: "Your balances and audit log are sealed with AES-GCM keys that never leave the keychain.",
            symbol: "lock.rectangle.stack"
        ),
        .init(
            title: "Transparent by design",
            body: "Review every sensitive action in the audit log. No hidden calls, no surprises.",
            symbol: "list.bullet.rectangle"
        )
    ]

    var pageIndex: Int = 0
    private let onComplete: () -> Void

    init(onComplete: @escaping () -> Void) {
        self.onComplete = onComplete
    }

    var isLastPage: Bool { pageIndex == Self.pages.count - 1 }

    func advance() {
        if isLastPage {
            onComplete()
        } else {
            pageIndex += 1
        }
    }

    func skip() { onComplete() }
}
