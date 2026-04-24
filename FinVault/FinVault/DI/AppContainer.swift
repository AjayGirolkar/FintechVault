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

    lazy var billersRepository: any BillersRepositorying = MockBillersRepository()
    lazy var beneficiariesRepository: any BeneficiariesRepositorying = MockBeneficiariesRepository()
    lazy var offersRepository: any OffersRepositorying = MockOffersRepository()

    lazy var notificationsStore: NotificationsStore = NotificationsStore(seed: MockNotificationsRepository.seed())
    lazy var notificationsRepository: any NotificationsRepositorying = MockNotificationsRepository(store: notificationsStore)

    lazy var cardsRepository: any CardsRepositorying = MockCardsRepository()
    lazy var statementsRepository: any StatementsRepositorying = MockStatementsRepository()
    lazy var mandatesRepository: any MandatesRepositorying = MockMandatesRepository()

    lazy var sipsRepository: any SIPsRepositorying = MockSIPsRepository()
    lazy var goalsRepository: any GoalsRepositorying = MockGoalsRepository()
    lazy var portfolioRepository: any PortfolioRepositorying = MockPortfolioRepository()
    lazy var holdingsRepository: any HoldingsRepositorying = MockHoldingsRepository(sips: MockSIPsRepository.seed())

    lazy var userProfileRepository: any UserProfileRepositorying = MockUserProfileRepository()
    lazy var addressesRepository: any AddressesRepositorying = MockAddressesRepository()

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
