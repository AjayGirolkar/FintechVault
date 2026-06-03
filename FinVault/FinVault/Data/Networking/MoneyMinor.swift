import Foundation
import SharedUtils

extension Money {
    /// The amount in integer minor units (paise) for `*_minor` `bigint` columns — the write-side
    /// inverse of the `Decimal(row.fooMinor) / 100` decode used across the Live repositories.
    /// Rounds half-up at scale 0 so exact currency decimals serialise without float drift.
    var minorUnits: Int {
        let handler = NSDecimalNumberHandler(
            roundingMode: .plain,
            scale: 0,
            raiseOnExactness: false,
            raiseOnOverflow: false,
            raiseOnUnderflow: false,
            raiseOnDivideByZero: false
        )
        return NSDecimalNumber(decimal: amount * 100)
            .rounding(accordingToBehavior: handler)
            .intValue
    }
}
