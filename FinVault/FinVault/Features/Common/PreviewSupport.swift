#if DEBUG
import Foundation
import LocalAuthentication

enum PreviewFactory {
    static let accounts: [Account] = [
        Account(
            id: DemoSeed.checkingID, kind: .checking,
            displayName: "Everyday Checking",
            accountNumberSuffix: "4821",
            balance: Money(amount: 6_482.19)
        ),
        Account(
            id: DemoSeed.savingsID, kind: .savings,
            displayName: "High-Yield Savings",
            accountNumberSuffix: "9173",
            balance: Money(amount: 24_150.00)
        ),
        Account(
            id: DemoSeed.investmentID, kind: .investment,
            displayName: "Brokerage",
            accountNumberSuffix: "5512",
            balance: Money(amount: 92_305.44)
        )
    ]

    static var netWorth: Money {
        accounts.reduce(Money.zero) { $0 + $1.balance }
    }

    static var netWorthTrend: [BalancePoint] {
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.startOfDay(for: Date())
        return (0..<30).map { offset in
            let date = calendar.date(byAdding: .day, value: -29 + offset, to: today) ?? today
            let progress = Double(offset) / 29.0
            let value = 115_000.0 + 8_000.0 * progress + sin(progress * .pi * 3) * 2_200
            return BalancePoint(date: date, balance: Money(amount: Decimal(value)))
        }
    }

    static func balanceHistory(start: Double) -> [BalancePoint] {
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.startOfDay(for: Date())
        return (0..<30).map { offset in
            let date = calendar.date(byAdding: .day, value: -29 + offset, to: today) ?? today
            let progress = Double(offset) / 29.0
            let value = start + 1_400 * progress + sin(progress * .pi * 2) * 340
            return BalancePoint(date: date, balance: Money(amount: Decimal(value)))
        }
    }

    static var transactions: [Transaction] {
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.startOfDay(for: Date())
        let samples: [(String, String?, Double, Transaction.Direction)] = [
            ("Blue Bottle Coffee", "Morning flat white", 6.75,  .debit),
            ("Employer Payroll",   "Salary",             3_200, .credit),
            ("Whole Foods",        nil,                   84.21, .debit),
            ("Lyft",               "Ride to office",      18.40, .debit),
            ("Apple",              "iCloud+",             2.99,  .debit),
            ("Trader Joe's",       "Groceries",           42.10, .debit),
            ("Delta Air Lines",    "SFO → JFK",           412.00, .debit),
            ("Netflix",            nil,                   15.99, .debit)
        ]
        return samples.enumerated().map { offset, spec in
            let date = calendar.date(byAdding: .day, value: -offset, to: today) ?? today
            return Transaction(
                id: UUID(), accountID: DemoSeed.checkingID, date: date,
                merchant: spec.0, memo: spec.1,
                amount: Money(amount: Decimal(spec.2)), direction: spec.3
            )
        }
    }

    static var auditEvents: [AuditEvent] {
        let now = Date()
        return [
            AuditEvent(id: UUID(), timestamp: now.addingTimeInterval(-60),     kind: .appLaunch,                outcome: .info,    detail: nil),
            AuditEvent(id: UUID(), timestamp: now.addingTimeInterval(-50),     kind: .attestationSucceeded,     outcome: .success, detail: nil),
            AuditEvent(id: UUID(), timestamp: now.addingTimeInterval(-45),     kind: .biometricUnlockSucceeded, outcome: .success, detail: nil),
            AuditEvent(id: UUID(), timestamp: now.addingTimeInterval(-30),     kind: .transferSubmitted,        outcome: .info,    detail: "txn: 4f2c9a1b"),
            AuditEvent(id: UUID(), timestamp: now.addingTimeInterval(-28),     kind: .transferSucceeded,        outcome: .success, detail: "txn: 4f2c9a1b"),
            AuditEvent(id: UUID(), timestamp: now.addingTimeInterval(-10),     kind: .keyRotated,               outcome: .success, detail: nil)
        ]
    }

    static var dashboardSnapshot: DashboardSnapshot {
        DashboardSnapshot(accounts: accounts, netWorth: netWorth, netWorthTrend: netWorthTrend)
    }

    static var accountDetail: AccountDetail {
        AccountDetail(
            account: accounts[0],
            history: balanceHistory(start: 5_900),
            transactions: transactions
        )
    }

    static var transferRequest: TransferRequest {
        TransferRequest(
            sourceID: accounts[0].id,
            destinationID: accounts[1].id,
            amount: Money(amount: 250),
            memo: "Rent split"
        )
    }

    static var transferReceipt: TransferReceipt {
        TransferReceipt(
            transactionID: UUID(uuidString: "4F2C9A1B-1234-4321-ABCD-000000000000") ?? UUID(),
            submittedAt: Date(),
            request: transferRequest
        )
    }

    static var homeSnapshot: HomeSnapshot {
        HomeSnapshot(
            greeting: "Good morning, Ajay",
            avatarInitials: "RS",
            unreadNotifications: 3,
            netWorth: netWorth,
            netWorthDelta: Money(amount: 420),
            netWorthDeltaPercent: 1.8,
            netWorthTrend: netWorthTrend,
            accounts: Array(accounts.prefix(3)),
            upcomingBills: [
                SavedBill(id: UUID(), billerName: "BESCOM", nickname: "Electricity", dueDate: Date().addingTimeInterval(2 * 86400), amountDue: Money(amount: 1_240)),
                SavedBill(id: UUID(), billerName: "Airtel", nickname: "Mobile", dueDate: Date().addingTimeInterval(5 * 86400), amountDue: Money(amount: 399))
            ],
            recentPayees: [
                Beneficiary(id: UUID(), displayName: "Anita", vpa: "anita@upi"),
                Beneficiary(id: UUID(), displayName: "Rahul", vpa: "rahul@upi"),
                Beneficiary(id: UUID(), displayName: "Meera", vpa: "meera@upi"),
                Beneficiary(id: UUID(), displayName: "Vikram", vpa: "vikram@upi"),
                Beneficiary(id: UUID(), displayName: "Neha", vpa: "neha@upi")
            ],
            offers: [
                Offer(id: UUID(), title: "Start a SIP", subtitle: "Automate investing in 2 mins", ctaTitle: "Explore", deepLink: .wealth)
            ]
        )
    }
}

struct PreviewLoadDashboardUseCase: LoadDashboardUseCasing {
    var snapshot: DashboardSnapshot = PreviewFactory.dashboardSnapshot
    var error: VaultError?
    func execute() async throws -> DashboardSnapshot {
        if let error { throw error }
        return snapshot
    }
}

struct PreviewLoadHomeSnapshotUseCase: LoadHomeSnapshotUseCasing {
    var snapshot: HomeSnapshot = PreviewFactory.homeSnapshot
    var error: VaultError?
    func execute(now: Date) async throws -> HomeSnapshot {
        if let error { throw error }
        return snapshot
    }
}

struct PreviewLoadAccountDetailUseCase: LoadAccountDetailUseCasing {
    var detail: AccountDetail = PreviewFactory.accountDetail
    func execute(accountID: UUID) async throws -> AccountDetail { detail }
}

struct PreviewUnlockUseCase: UnlockUseCasing {
    var availabilityValue: BiometricAvailability = .available(.faceID)
    var unlockError: VaultError?
    func availability() -> BiometricAvailability { availabilityValue }
    func unlock() async throws {
        if let unlockError { throw unlockError }
    }
    func lockoutRemaining() throws -> TimeInterval { 0 }
}

struct PreviewSubmitTransferUseCase: SubmitTransferUseCasing {
    func validate(_ request: TransferRequest, accounts: [Account]) throws {}
    func execute(_ request: TransferRequest) async throws -> TransferReceipt {
        TransferReceipt(transactionID: UUID(), submittedAt: Date(), request: request)
    }
}

struct PreviewRotateKeyUseCase: RotateKeyUseCasing {
    func execute() async throws {}
}

struct PreviewAuditLogRepository: AuditLogRepositorying {
    var events: [AuditEvent] = PreviewFactory.auditEvents
    func append(_ event: AuditEvent) async throws {}
    func recent(limit: Int) async throws -> [AuditEvent] {
        Array(events.prefix(limit))
    }
}

struct PreviewOTPUseCase: OTPUseCasing {
    var code: String = "123456"
    func issue() -> OTPChallenge {
        OTPChallenge(code: code, issuedAt: Date(), ttl: 120)
    }
    func verify(entered: String, against challenge: OTPChallenge) throws {
        guard entered == challenge.code else { throw VaultError.validation(.otpMismatch) }
    }
}

// MARK: – Accounts tab previews

struct PreviewLoadAccountsOverviewUseCase: LoadAccountsOverviewUseCasing {
    var error: VaultError?
    func execute() async throws -> AccountsOverview {
        if let error { throw error }
        let bills = try! await MockBillersRepository().savedBills()
        return AccountsOverview(
            accounts: PreviewFactory.accounts,
            creditCards: MockCardsRepository.seed(),
            savedBills: bills,
            mandatesCount: 2
        )
    }
}

struct PreviewLoadCardDetailUseCase: LoadCardDetailUseCasing {
    var error: VaultError?
    func execute(cardID: UUID) async throws -> CardDetail {
        if let error { throw error }
        let repo = MockCardsRepository()
        guard let card = try await repo.fetchDetail(id: cardID) else {
            throw VaultError.accounts(.cardNotFound)
        }
        let txns = try await repo.recentTransactions(cardID: cardID, limit: 10)
        return CardDetail(card: card, recentTransactions: txns)
    }
}

struct PreviewRevealCardPANUseCase: RevealCardPANUseCasing {
    func execute(cardID: UUID) async throws -> String {
        try? await Task.sleep(for: .seconds(1))
        return "4321 5135 5865 4821"
    }
}

struct PreviewCreateAutopayMandateUseCase: CreateAutopayMandateUseCasing {
    func execute(_ request: NewMandateRequest) async throws -> AutopayMandate {
        AutopayMandate(
            id: UUID(), billID: request.billID,
            billerName: request.billerName, billerIcon: request.billerIcon,
            maxAmount: request.maxAmount, frequency: request.frequency,
            startDate: request.startDate, endDate: request.endDate,
            status: .active, createdAt: Date()
        )
    }
}

struct PreviewRevokeAutopayMandateUseCase: RevokeAutopayMandateUseCasing {
    func execute(mandateID: UUID) async throws {}
}

struct PreviewLoadStatementsUseCase: LoadStatementsUseCasing {
    func execute(ownerID: UUID) async throws -> [Statement] {
        MockStatementsRepository.seed(for: ownerID, ownerName: "HDFC Millennia")
    }
}
#endif
