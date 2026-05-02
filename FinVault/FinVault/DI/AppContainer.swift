import Foundation
import SwiftData

@MainActor
final class AppContainer {
    let launchArguments: Set<String>

    init(launchArguments: [String] = CommandLine.arguments) {
        self.launchArguments = Set(launchArguments)
    }

    var isUITesting: Bool { launchArguments.contains("-uiTest") }
    var fakeBiometricSuccess: Bool { launchArguments.contains("-fakeBiometricSuccess") }
    var fakeBiometricFailure: Bool { launchArguments.contains("-fakeBiometricFailure") }
    var useLiveAPI: Bool {
        launchArguments.contains("-liveAPI") ||
        ProcessInfo.processInfo.environment["FINVAULT_USE_LIVE_API"] == "1"
    }
    var liveAPIBaseURL: URL {
        let str = ProcessInfo.processInfo.environment["FINVAULT_API_BASE_URL"] ?? "https://api.finvault.app"
        return URL(string: str) ?? URL(string: "https://api.finvault.app")!
    }

    lazy var cacheStore: CacheStore = CacheStore()

    lazy var apiClient: APIClient = {
        useLiveAPI
            ? APIClient(mode: .live(baseURL: liveAPIBaseURL))
            : APIClient(mode: .mock)
    }()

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

    lazy var accountsRepository: any AccountsRepositorying = {
        useLiveAPI
            ? CachedAccountsRepository(live: LiveAccountsRepository(apiClient: apiClient), cache: cacheStore) as any AccountsRepositorying
            : MockAccountsRepository(store: secureStore) as any AccountsRepositorying
    }()
    lazy var transactionsRepository: any TransactionsRepositorying = {
        useLiveAPI
            ? CachedTransactionsRepository(live: LiveTransactionsRepository(apiClient: apiClient), cache: cacheStore) as any TransactionsRepositorying
            : MockTransactionsRepository(store: secureStore) as any TransactionsRepositorying
    }()
    lazy var auditLogRepository: any AuditLogRepositorying = MockAuditLogRepository(store: secureStore)

    lazy var billersRepository: any BillersRepositorying = {
        useLiveAPI
            ? CachedBillersRepository(live: LiveBillersRepository(apiClient: apiClient), cache: cacheStore) as any BillersRepositorying
            : MockBillersRepository() as any BillersRepositorying
    }()
    
    lazy var beneficiariesRepository: any BeneficiariesRepositorying = {
        useLiveAPI
            ? CachedBeneficiariesRepository(live: LiveBeneficiariesRepository(apiClient: apiClient), cache: cacheStore) as any BeneficiariesRepositorying
            : MockBeneficiariesRepository() as any BeneficiariesRepositorying
    }()
    lazy var offersRepository: any OffersRepositorying = {
        useLiveAPI
            ? CachedOffersRepository(live: LiveOffersRepository(apiClient: apiClient), cache: cacheStore) as any OffersRepositorying
            : MockOffersRepository() as any OffersRepositorying
    }()

    lazy var notificationsStore: NotificationsStore = NotificationsStore(seed: MockNotificationsRepository.seed())
    lazy var notificationsRepository: any NotificationsRepositorying = {
        useLiveAPI
            ? CachedNotificationsRepository(live: LiveNotificationsRepository(apiClient: apiClient), cache: cacheStore) as any NotificationsRepositorying
            : MockNotificationsRepository(store: notificationsStore) as any NotificationsRepositorying
    }()

    lazy var cardsRepository: any CardsRepositorying = {
        useLiveAPI
            ? CachedCardsRepository(live: LiveCardsRepository(apiClient: apiClient), cache: cacheStore) as any CardsRepositorying
            : MockCardsRepository() as any CardsRepositorying
    }()
    lazy var statementsRepository: any StatementsRepositorying = {
        useLiveAPI
            ? CachedStatementsRepository(live: LiveStatementsRepository(apiClient: apiClient), cache: cacheStore) as any StatementsRepositorying
            : MockStatementsRepository() as any StatementsRepositorying
    }()
    lazy var mandatesRepository: any MandatesRepositorying = {
        useLiveAPI
            ? CachedMandatesRepository(live: LiveMandatesRepository(apiClient: apiClient), cache: cacheStore) as any MandatesRepositorying
            : MockMandatesRepository() as any MandatesRepositorying
    }()

    lazy var sipsRepository: any SIPsRepositorying = {
        useLiveAPI
            ? CachedSIPsRepository(live: LiveSIPsRepository(apiClient: apiClient), cache: cacheStore) as any SIPsRepositorying
            : MockSIPsRepository() as any SIPsRepositorying
    }()
    lazy var goalsRepository: any GoalsRepositorying = {
        useLiveAPI
            ? CachedGoalsRepository(live: LiveGoalsRepository(apiClient: apiClient), cache: cacheStore) as any GoalsRepositorying
            : MockGoalsRepository() as any GoalsRepositorying
    }()
    lazy var portfolioRepository: any PortfolioRepositorying = {
        useLiveAPI
            ? CachedPortfolioRepository(live: LivePortfolioRepository(apiClient: apiClient), cache: cacheStore) as any PortfolioRepositorying
            : MockPortfolioRepository() as any PortfolioRepositorying
    }()
    lazy var holdingsRepository: any HoldingsRepositorying = {
        useLiveAPI
            ? CachedHoldingsRepository(live: LiveHoldingsRepository(apiClient: apiClient), cache: cacheStore) as any HoldingsRepositorying
            : MockHoldingsRepository(sips: MockSIPsRepository.seed()) as any HoldingsRepositorying
    }()

    lazy var userProfileRepository: any UserProfileRepositorying = {
        useLiveAPI
            ? CachedUserProfileRepository(live: LiveUserProfileRepository(apiClient: apiClient), cache: cacheStore) as any UserProfileRepositorying
            : MockUserProfileRepository() as any UserProfileRepositorying
    }()
    lazy var addressesRepository: any AddressesRepositorying = {
        useLiveAPI
            ? CachedAddressesRepository(live: LiveAddressesRepository(apiClient: apiClient), cache: cacheStore) as any AddressesRepositorying
            : MockAddressesRepository() as any AddressesRepositorying
    }()

    lazy var paymentsRepository: any PaymentsRepositorying = MockPaymentsRepository()
    lazy var operatorsRepository: any OperatorsRepositorying = MockOperatorsRepository()
    lazy var trainsRepository: any TrainsRepositorying = MockTrainsRepository()
    lazy var flightsRepository: any FlightsRepositorying = MockFlightsRepository()
    lazy var bookingsRepository: any BookingsRepositorying = MockBookingsRepository()

    func makeUnlockUseCase() -> any UnlockUseCasing {
        UnlockUseCase(biometricAuthenticator: biometricAuthenticator, auditLog: auditLogRepository)
    }

    func makeLoadDashboardUseCase() -> any LoadDashboardUseCasing {
        LoadDashboardUseCase(accountsRepository: accountsRepository)
    }

    func makeLoadHomeSnapshotUseCase() -> any LoadHomeSnapshotUseCasing {
        LoadHomeSnapshotUseCase(
            loadDashboard: makeLoadDashboardUseCase(),
            billersRepository: billersRepository,
            beneficiariesRepository: beneficiariesRepository,
            offersRepository: offersRepository,
            notificationsRepository: notificationsRepository
        )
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

    func makeLoadAccountsOverviewUseCase() -> any LoadAccountsOverviewUseCasing {
        LoadAccountsOverviewUseCase(
            accountsRepository: accountsRepository,
            cardsRepository: cardsRepository,
            billersRepository: billersRepository,
            mandatesRepository: mandatesRepository
        )
    }

    func makeLoadCardDetailUseCase() -> any LoadCardDetailUseCasing {
        LoadCardDetailUseCase(cardsRepository: cardsRepository)
    }

    func makeRevealCardPANUseCase() -> any RevealCardPANUseCasing {
        RevealCardPANUseCase(
            cardsRepository: cardsRepository,
            biometricAuthenticator: biometricAuthenticator,
            auditLog: auditLogRepository
        )
    }

    func makeCreateAutopayMandateUseCase() -> any CreateAutopayMandateUseCasing {
        CreateAutopayMandateUseCase(
            mandatesRepository: mandatesRepository,
            biometricAuthenticator: biometricAuthenticator,
            auditLog: auditLogRepository
        )
    }

    func makeRevokeAutopayMandateUseCase() -> any RevokeAutopayMandateUseCasing {
        RevokeAutopayMandateUseCase(
            mandatesRepository: mandatesRepository,
            biometricAuthenticator: biometricAuthenticator,
            auditLog: auditLogRepository
        )
    }

    func makeLoadStatementsUseCase() -> any LoadStatementsUseCasing {
        LoadStatementsUseCase(repository: statementsRepository)
    }

    func makeLoadPortfolioUseCase() -> any LoadPortfolioUseCasing {
        LoadPortfolioUseCase(repository: portfolioRepository)
    }

    func makeLoadHoldingsForClassUseCase() -> any LoadHoldingsForClassUseCasing {
        LoadHoldingsForClassUseCase(repository: holdingsRepository)
    }

    func makeLoadHoldingDetailUseCase() -> any LoadHoldingDetailUseCasing {
        LoadHoldingDetailUseCase(repository: holdingsRepository)
    }

    func makePauseSIPUseCase() -> any PauseSIPUseCasing {
        PauseSIPUseCase(sipsRepository: sipsRepository, biometricAuthenticator: biometricAuthenticator, auditLog: auditLogRepository)
    }

    func makeResumeSIPUseCase() -> any ResumeSIPUseCasing {
        ResumeSIPUseCase(sipsRepository: sipsRepository, biometricAuthenticator: biometricAuthenticator, auditLog: auditLogRepository)
    }

    func makeCancelSIPUseCase() -> any CancelSIPUseCasing {
        CancelSIPUseCase(sipsRepository: sipsRepository, biometricAuthenticator: biometricAuthenticator, auditLog: auditLogRepository)
    }

    func makeLoadGoalsUseCase() -> any LoadGoalsUseCasing {
        LoadGoalsUseCase(repository: goalsRepository)
    }

    func makeUpsertGoalUseCase() -> any UpsertGoalUseCasing {
        UpsertGoalUseCase(repository: goalsRepository)
    }

    func makeDeleteGoalUseCase() -> any DeleteGoalUseCasing {
        DeleteGoalUseCase(repository: goalsRepository, biometricAuthenticator: biometricAuthenticator, auditLog: auditLogRepository)
    }

    func makeScanQRUseCase() -> any ScanQRUseCasing {
        ScanQRUseCase()
    }

    func makePayViaUPIUseCase() -> any PayViaUPIUseCasing {
        PayViaUPIUseCase(
            paymentsRepository: paymentsRepository,
            accountsRepository: accountsRepository,
            biometricAuthenticator: biometricAuthenticator,
            appAttestService: appAttestService,
            auditLog: auditLogRepository
        )
    }

    func makeRequestMoneyUseCase() -> any RequestMoneyUseCasing {
        RequestMoneyUseCase(
            paymentsRepository: paymentsRepository,
            biometricAuthenticator: biometricAuthenticator,
            auditLog: auditLogRepository
        )
    }

    func makeFetchBillUseCase() -> any FetchBillUseCasing {
        FetchBillUseCase(billersRepository: billersRepository)
    }

    func makePayBillUseCase() -> any PayBillUseCasing {
        PayBillUseCase(
            paymentsRepository: paymentsRepository,
            accountsRepository: accountsRepository,
            biometricAuthenticator: biometricAuthenticator,
            appAttestService: appAttestService,
            auditLog: auditLogRepository
        )
    }

    func makeRechargeUseCase() -> any RechargeUseCasing {
        RechargeUseCase(
            paymentsRepository: paymentsRepository,
            accountsRepository: accountsRepository,
            biometricAuthenticator: biometricAuthenticator,
            auditLog: auditLogRepository
        )
    }

    func makeSearchTrainsUseCase() -> any SearchTrainsUseCasing {
        SearchTrainsUseCase(trainsRepository: trainsRepository)
    }

    func makeBookTrainUseCase() -> any BookTrainUseCasing {
        BookTrainUseCase(
            bookingsRepository: bookingsRepository,
            accountsRepository: accountsRepository,
            biometricAuthenticator: biometricAuthenticator,
            appAttestService: appAttestService,
            auditLog: auditLogRepository
        )
    }

    func makeSearchFlightsUseCase() -> any SearchFlightsUseCasing {
        SearchFlightsUseCase(flightsRepository: flightsRepository)
    }

    func makeBookFlightUseCase() -> any BookFlightUseCasing {
        BookFlightUseCase(
            bookingsRepository: bookingsRepository,
            accountsRepository: accountsRepository,
            biometricAuthenticator: biometricAuthenticator,
            appAttestService: appAttestService,
            auditLog: auditLogRepository
        )
    }

    func makeLoadTransactionHistoryUseCase() -> any LoadTransactionHistoryUseCasing {
        LoadTransactionHistoryUseCase(paymentsRepository: paymentsRepository)
    }

    func makeLoadProfileUseCase() -> any LoadProfileUseCasing {
        LoadProfileUseCase(
            profileRepository: userProfileRepository,
            addressesRepository: addressesRepository,
            beneficiariesRepository: beneficiariesRepository
        )
    }

    func makeUpdateProfileUseCase() -> any UpdateProfileUseCasing {
        UpdateProfileUseCase(
            profileRepository: userProfileRepository,
            biometricAuthenticator: biometricAuthenticator,
            auditLog: auditLogRepository
        )
    }

    func makeUpsertAddressUseCase() -> any UpsertAddressUseCasing {
        UpsertAddressUseCase(
            addressesRepository: addressesRepository,
            biometricAuthenticator: biometricAuthenticator,
            auditLog: auditLogRepository
        )
    }

    func makeManageBeneficiariesUseCase() -> any ManageBeneficiariesUseCasing {
        ManageBeneficiariesUseCase(
            beneficiariesRepository: beneficiariesRepository,
            biometricAuthenticator: biometricAuthenticator,
            auditLog: auditLogRepository
        )
    }

    func makeRevealSensitiveFieldUseCase() -> any RevealSensitiveFieldUseCasing {
        RevealSensitiveFieldUseCase(
            biometricAuthenticator: biometricAuthenticator,
            auditLog: auditLogRepository
        )
    }

    lazy var aiProvider: any AIProviding = {
        let key = APIKeys.perplexityAPIKey
        if key.isEmpty || key.contains("REPLACE_ME") {
            print("⚠️ PERPLEXITY_API_KEY not configured - add it to your xcconfig secrets file")
        }
        //return OpenAIProvider(apiKey: key)
        return PerplexityProvider(apiKey: key)
    }()

    func makeFinAIViewModel(snapshot: PortfolioSnapshot) -> FinAIViewModel {
        FinAIViewModel(provider: aiProvider, context: FinAIContext(snapshot: snapshot))
    }

    func makePortfolioAIAnalysisViewModel(snapshot: PortfolioSnapshot) -> PortfolioAIAnalysisViewModel {
        PortfolioAIAnalysisViewModel(
            provider: aiProvider,
            context: PortfolioAIAnalysisContext(snapshot: snapshot)
        )
    }

    func makeExportDataUseCase() -> any ExportDataUseCasing {
        ExportDataUseCase(
            biometricAuthenticator: biometricAuthenticator,
            auditLog: auditLogRepository
        )
    }

    func makeDeleteAccountUseCase() -> any DeleteAccountUseCasing {
        DeleteAccountUseCase(
            profileRepository: userProfileRepository,
            biometricAuthenticator: biometricAuthenticator,
            auditLog: auditLogRepository
        )
    }

    func makeUpdatePaymentPreferencesUseCase() -> any UpdatePaymentPreferencesUseCasing {
        UpdatePaymentPreferencesUseCase(
            profileRepository: userProfileRepository,
            biometricAuthenticator: biometricAuthenticator,
            auditLog: auditLogRepository
        )
    }

    // MARK: - Auth services

    lazy var authSessionStore: AuthSessionStore = AuthSessionStore()
    lazy var authUserStore: any AuthUserStoreing = MockAuthUserStore()
    lazy var tokenProvider: any TokenProviding = MockTokenProvider()
    lazy var signInUseCase: any SignInUseCasing = MockSignInUseCase()
    lazy var signUpUseCase: any SignUpUseCasing = MockSignUpUseCase()
    lazy var resetPasswordUseCase: any ResetPasswordUseCasing = MockResetPasswordUseCase()
    lazy var socialAuthService: any SocialAuthServicing = MockSocialAuthService()
    lazy var phoneAuthService: any PhoneAuthServicing = MockPhoneAuthService()
    lazy var emailLinkAuthService: any EmailLinkAuthServicing = MockEmailLinkAuthService()
}
