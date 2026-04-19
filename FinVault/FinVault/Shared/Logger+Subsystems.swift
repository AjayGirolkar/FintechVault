import OSLog

extension Logger {
    private static let subsystem = "com.ajaygirolkar.fintechvault"

    static let app      = Logger(subsystem: subsystem, category: "app")
    static let security = Logger(subsystem: subsystem, category: "security")
    static let network  = Logger(subsystem: subsystem, category: "network")
    static let data     = Logger(subsystem: subsystem, category: "data")
    static let ui       = Logger(subsystem: subsystem, category: "ui")
}
