import OSLog

/// Central OSLog subsystem + categories. Replaces scattered inline
/// `Logger(subsystem:category:)` literals (ROADMAP P1 #74) so every layer
/// logs under one searchable subsystem in Console / Instruments.
///
/// Privacy: status codes / counts use `privacy: .public`; anything that could
/// identify a user (ids, amounts, PAN, tokens) uses `privacy: .private`.
enum Log {
    private static let subsystem = "com.ajaygirolkar.fintechvault"

    static let app          = Logger(subsystem: subsystem, category: "app")
    static let payment      = Logger(subsystem: subsystem, category: "payment")
    static let network      = Logger(subsystem: subsystem, category: "network")
    static let security     = Logger(subsystem: subsystem, category: "security")
    static let featureFlags = Logger(subsystem: subsystem, category: "feature-flags")
    static let metrics      = Logger(subsystem: subsystem, category: "metrics")
}
