import Foundation

actor SecureStoreActor {
    private let crypto: any CryptoServicing

    private var accounts: [Account] = []
    private var transactions: [UUID: [Transaction]] = [:]
    private var balanceHistory: [UUID: [BalancePoint]] = [:]
    private var auditLog: [AuditEvent] = []
    private var isSeeded = false

    init(crypto: any CryptoServicing) {
        self.crypto = crypto
    }

    func seedIfNeeded(_ seed: @Sendable () -> SecureStoreSeed) {
        guard !isSeeded else { return }
        let payload = seed()
        accounts = payload.accounts
        transactions = payload.transactions
        balanceHistory = payload.balanceHistory
        isSeeded = true
    }

    func allAccounts() -> [Account] { accounts }

    func balanceHistory(for id: UUID) -> [BalancePoint] {
        balanceHistory[id] ?? []
    }

    func netWorthHistory() -> [BalancePoint] {
        guard let first = balanceHistory.values.first else { return [] }
        let dates = first.map(\.date)
        let currency = accounts.first?.balance.currencyCode ?? "USD"
        return dates.enumerated().map { index, date in
            let total = balanceHistory.values.reduce(Decimal(0)) { partial, series in
                guard index < series.count else { return partial }
                return partial + series[index].balance.amount
            }
            return BalancePoint(date: date, balance: Money(amount: total, currencyCode: currency))
        }
    }

    func transactions(for id: UUID) -> [Transaction] {
        transactions[id] ?? []
    }

    func appendTransaction(_ txn: Transaction) {
        transactions[txn.accountID, default: []].insert(txn, at: 0)
    }

    func applyTransfer(from source: UUID, to destination: UUID, amount: Money) throws {
        guard let sourceIdx = accounts.firstIndex(where: { $0.id == source }) else {
            throw VaultError.validation(.unknown)
        }
        guard let destIdx = accounts.firstIndex(where: { $0.id == destination }) else {
            throw VaultError.validation(.unknown)
        }
        guard accounts[sourceIdx].balance.amount >= amount.amount else {
            throw VaultError.validation(.amountExceedsBalance)
        }
        accounts[sourceIdx] = accounts[sourceIdx].with(balance: accounts[sourceIdx].balance - amount)
        accounts[destIdx]   = accounts[destIdx].with(balance: accounts[destIdx].balance + amount)
    }

    func appendAudit(_ event: AuditEvent) {
        auditLog.insert(event, at: 0)
        if auditLog.count > 200 {
            auditLog.removeLast(auditLog.count - 200)
        }
    }

    func recentAudit(limit: Int) -> [AuditEvent] {
        Array(auditLog.prefix(limit))
    }

    func reEncryptAll() throws {
        for event in auditLog {
            if let data = event.detail?.data(using: .utf8) {
                let sealed = try crypto.seal(data)
                _ = try crypto.open(sealed)
            }
        }
    }
}

struct SecureStoreSeed: Sendable {
    let accounts: [Account]
    let transactions: [UUID: [Transaction]]
    let balanceHistory: [UUID: [BalancePoint]]
}

private extension Account {
    func with(balance: Money) -> Account {
        Account(
            id: id,
            kind: kind,
            displayName: displayName,
            accountNumberSuffix: accountNumberSuffix,
            balance: balance
        )
    }
}
