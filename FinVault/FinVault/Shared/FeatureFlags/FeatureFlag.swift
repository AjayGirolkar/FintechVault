import Foundation

/// Remotely-controlled flags. Adding code behind a flag lets us ship a binary
/// "dark" and turn the feature on server-side, and kill a money flow without an
/// App Store update (ADR-0005). The `rawValue` is the key in the backend table.
enum FeatureFlag: String, CaseIterable, Sendable {
    case razorpayEnabled = "razorpay_enabled"
    case newTransferFlow = "new_transfer_flow"
    case killTransfers   = "kill_transfers"   // kill-switch: true => transfers disabled
    case killPayments    = "kill_payments"    // kill-switch: true => payments disabled

    /// `true` when this flag is an emergency kill-switch (inverted semantics).
    var isKillSwitch: Bool {
        switch self {
        case .killTransfers, .killPayments: return true
        case .razorpayEnabled, .newTransferFlow: return false
        }
    }

    /// Value used only when the provider has **never** successfully fetched
    /// (e.g. brand-new install, offline). Once fetched, last-known-good cache
    /// is preferred so a transient network blip never flips a flag.
    ///
    /// - Features fail **off** (stay dark until config confirms).
    /// - Kill-switches default **not-killed** to preserve availability for a
    ///   first-launch/offline user; an actual kill decision is cached and
    ///   survives transient fetch failures.
    var safeDefault: Bool {
        switch self {
        case .razorpayEnabled, .newTransferFlow: return false
        case .killTransfers, .killPayments:      return false
        }
    }
}
