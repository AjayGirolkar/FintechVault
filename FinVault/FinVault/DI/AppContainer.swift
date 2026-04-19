import Foundation

@MainActor
final class AppContainer {
    let launchArguments: Set<String>

    init(launchArguments: [String] = CommandLine.arguments) {
        self.launchArguments = Set(launchArguments)
    }

    var isUITesting: Bool { launchArguments.contains("-uiTest") }
    var fakeBiometricSuccess: Bool { launchArguments.contains("-fakeBiometricSuccess") }
    var fakeBiometricFailure: Bool { launchArguments.contains("-fakeBiometricFailure") }

    lazy var keychainService: any KeychainServicing = KeychainService()
    lazy var cryptoService: any CryptoServicing = CryptoService(keychain: keychainService)

    lazy var biometricAuthenticator: any BiometricAuthenticating = {
        if fakeBiometricSuccess { return StubBiometricAuthenticator(mode: .alwaysSucceed) }
        if fakeBiometricFailure { return StubBiometricAuthenticator(mode: .alwaysFail(.biometric(.authenticationFailed))) }
        return BiometricAuthenticator(keychain: keychainService)
    }()

    lazy var appAttestService: any AppAttestServicing = {
        if isUITesting {
            return StubAppAttestService(result: .degraded(reason: "uiTest"))
        }
        return AppAttestService(keychain: keychainService)
    }()

    lazy var certificatePinningValidator: CertificatePinningValidator = .init(pinnedSPKIHashes: [])

    lazy var secureStore: SecureStoreActor = SecureStoreActor(crypto: cryptoService)

    lazy var accountsRepository: any AccountsRepositorying = MockAccountsRepository(store: secureStore)
    lazy var transactionsRepository: any TransactionsRepositorying = MockTransactionsRepository(store: secureStore)
    lazy var auditLogRepository: any AuditLogRepositorying = MockAuditLogRepository(store: secureStore)

    func makeUnlockUseCase() -> any UnlockUseCasing {
        UnlockUseCase(biometricAuthenticator: biometricAuthenticator, auditLog: auditLogRepository)
    }

    func makeLoadDashboardUseCase() -> any LoadDashboardUseCasing {
        LoadDashboardUseCase(accountsRepository: accountsRepository)
    }

    func makeLoadAccountDetailUseCase() -> any LoadAccountDetailUseCasing {
        LoadAccountDetailUseCase(
            accountsRepository: accountsRepository,
            transactionsRepository: transactionsRepository
        )
    }

    func makeSubmitTransferUseCase() -> any SubmitTransferUseCasing {
        SubmitTransferUseCase(
            accountsRepository: accountsRepository,
            transactionsRepository: transactionsRepository,
            auditLog: auditLogRepository,
            biometricAuthenticator: biometricAuthenticator,
            appAttestService: appAttestService
        )
    }

    func makeRotateKeyUseCase() -> any RotateKeyUseCasing {
        RotateKeyUseCase(cryptoService: cryptoService, auditLog: auditLogRepository)
    }

    func makeOTPUseCase() -> any OTPUseCasing { OTPUseCase() }
}
