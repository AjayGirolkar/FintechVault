import Foundation
import SwiftData

/// SwiftData persistence model for `Transaction`. Lives only inside the
/// `SwiftDataTransactionsStore` actor — never crosses an actor boundary.
/// `Money` is split into `currencyCode` + integer `minorUnits` (the write-side
/// inverse of `Decimal(minorUnits) / 100`) so amounts round-trip without float drift.
@Model
final class TransactionEntity {
    @Attribute(.unique) var id: UUID
    var accountID: UUID
    var date: Date
    var merchant: String
    var memo: String?
    var currencyCode: String
    var minorUnits: Int
    var direction: String
    /// When this row was last written from the remote (drives TTL revalidation).
    var fetchedAt: Date

    init(
        id: UUID,
        accountID: UUID,
        date: Date,
        merchant: String,
        memo: String?,
        currencyCode: String,
        minorUnits: Int,
        direction: String,
        fetchedAt: Date
    ) {
        self.id = id
        self.accountID = accountID
        self.date = date
        self.merchant = merchant
        self.memo = memo
        self.currencyCode = currencyCode
        self.minorUnits = minorUnits
        self.direction = direction
        self.fetchedAt = fetchedAt
    }
}
