import Foundation

struct MockOffersRepository: OffersRepositorying {
    func activeOffers(limit: Int) async throws -> [Offer] {
        let all: [Offer] = [
            Offer(
                id: UUID(uuidString: "cccccccc-cccc-cccc-cccc-ccccccccccc1") ?? UUID(),
                title: "Start a SIP",
                subtitle: "Automate investing in 2 mins",
                ctaTitle: "Explore",
                deepLink: .wealth
            ),
            Offer(
                id: UUID(uuidString: "cccccccc-cccc-cccc-cccc-ccccccccccc2") ?? UUID(),
                title: "Pay bills on time",
                subtitle: "Set reminders for due dates",
                ctaTitle: "View bills",
                deepLink: .accounts
            ),
            Offer(
                id: UUID(uuidString: "cccccccc-cccc-cccc-cccc-ccccccccccc3") ?? UUID(),
                title: "Scan & pay faster",
                subtitle: "Try QR payments (demo)",
                ctaTitle: "Scan",
                deepLink: .transactions
            )
        ]
        return Array(all.prefix(limit))
    }
}

