import Foundation
import OSLog
import SwiftData

@MainActor
final class AppContainer {
    let launchArguments: Set<String>

    init(launchArguments: [String] = CommandLine.arguments) {
        self.launchArguments = Set(launchArguments)
    }

    var isUITesting: Bool { launchArguments.contains("-uiTest") }
    /// Screenshot harness: route splash straight to the tab bar, skipping the unlock gate (S-UI-4).
    var uiTestSkipUnlock: Bool { launchArguments.contains("-uiTestSkipUnlock") }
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
    var useOfflineStore: Bool {
        launchArguments.contains("-offlineStore") ||
        ProcessInfo.processInfo.environment["FINVAULT_OFFLINE"] == "1"
    }

    lazy var cacheStore: CacheStore = CacheStore()
    lazy var offlineTransactionsStore: SwiftDataTransactionsStore = SwiftDataTransactionsStore()

    static let authRedirectURL = URL(string: "finvault://auth-callback")!

    /// Auth is independent of `useLiveAPI` — live whenever Supabase keys configured.
    /// Data layer migration is incremental; auth ships before per-repo PostgREST work.
    lazy var supabaseAuthStack: SupabaseAuthStack? = {
        guard let url = BackendKeys.supabaseURL,
              !BackendKeys.supabaseAnonKey.isEmpty else {
            return nil
        }
        return SupabaseAuthStack(
            supabaseURL: url,
            supabaseAnonKey: BackendKeys.supabaseAnonKey,
            redirectURL: Self.authRedirectURL,
            keychain: keychainService
        )
    }()

    /// Single source of truth for the user JWT used by PostgREST + Edge Functions. Live whenever
    /// Supabase keys are present; see `SupabaseAuthSession` for why this replaces the iOSKit token
    /// provider on the data path (the iOSKit provider never surfaces the access token).
    lazy var supabaseAuthSession: SupabaseAuthSession? = {
        guard let url = BackendKeys.supabaseURL,
              !BackendKeys.supabaseAnonKey.isEmpty else { return nil }
        return SupabaseAuthSession(
            supabaseURL: url,
            anonKey: BackendKeys.supabaseAnonKey,
            keychain: keychainService,
            session: pinnedSession
        )
    }()

    /// Offline demo persona. When on, `supabaseREST` is nil so every repository falls back to its Mock
    /// (fixture-backed) implementation — the app runs with zero backend/network. Persisted so a relaunch
    /// stays in demo. Must be set before the first repository access (i.e. before routing to tabs),
    /// because repositories are `lazy` and cache whichever implementation they resolved first.
    static let demoModeKey = "finvault.demoMode"
    var isDemoMode: Bool = UserDefaults.standard.bool(forKey: AppContainer.demoModeKey)

    lazy var supabaseREST: SupabaseREST? = {
        guard !isDemoMode else { return nil }
        guard let url = BackendKeys.supabaseURL,
              !BackendKeys.supabaseAnonKey.isEmpty else { return nil }
        let authSession = supabaseAuthSession
        return SupabaseREST(
            supabaseURL: url,
            anonKey: BackendKeys.supabaseAnonKey,
            accessTokenProvider: authSession.map { authSession in
                { try await authSession.currentAccessToken() }
            },
            session: pinnedSession
        )
    }()

    lazy var apiClient: NetworkClient = {
        guard useLiveAPI else { return NetworkClient(mode: .mock(bundle: .main)) }
        let stack = supabaseAuthStack
        return NetworkClient(
            mode: .live(baseURL: liveAPIBaseURL),
            accessTokenProvider: stack.map { stack in
                { try await stack.tokenProvider.currentAccessToken() }
            }
        )
    }()

    lazy var keychainService: any KeychainServicing = KeychainService(service: "com.ajaygirolkar.fintechvault.keychain")
    lazy var cryptoService: any CryptoServicing = CryptoService(keychain: keychainService)

    lazy var biometricAuthenticator: any BiometricAuthenticating = {
        if fakeBiometricSuccess { return StubVaultBiometricAuthenticator(mode: .alwaysSucceed) }
        if fakeBiometricFailure { return StubVaultBiometricAuthenticator(mode: .alwaysFail(.biometric(.authenticationFailed))) }
        return VaultBiometricAuthenticator(keychain: keychainService)
    }()

    lazy var appAttestService: any AppAttestServicing = {
        if isUITesting {
            return StubAppAttestService(result: .degraded(reason: "uiTest"))
        }
        return AppAttestService(keychain: keychainService)
    }()

    lazy var certificatePinningValidator: CertificatePinningValidator = .init(pinnedSPKIHashes: Self.pinnedSPKIHashes)

    /// SPKI-hash pins for `ooewiyxjbpjhmvedauut.supabase.co` (leaf + intermediate, for rotation safety).
    /// **EMPTY until captured on-device.** Critical correctness trap: `CertificatePinningValidator`
    /// hashes `SecKeyCopyExternalRepresentation` (the raw key bytes — PKCS#1 for RSA / the X9.63 point
    /// for EC), **not** the DER SubjectPublicKeyInfo — so the standard
    /// `openssl … -pubin -outform der | dgst -sha256` pipeline produces a hash that will NEVER match.
    /// Capture the real value by logging `CertificatePinningValidator.spkiSHA256(for:)` over the live
    /// server chain once on-device, then paste the base64 here as `Data(base64Encoded:)`. Pinning
    /// auto-activates (`pinnedSession` below) the moment this set is non-empty.
    static let pinnedSPKIHashes: Set<Data> = []

    /// URLSession for the entire Supabase data path (REST + GoTrue auth + AI Edge Function). Uses a
    /// `PinnedURLSessionDelegate` only when pins exist — attaching it with an empty hash set would make
    /// the validator reject **every** TLS challenge (it trusts only chains matching a pin), so we fall
    /// back to `.shared` until `pinnedSPKIHashes` is populated. Wiring is in place; activation is one
    /// edit away (+ on-device hash verification).
    lazy var pinnedSession: URLSession = {
        guard !certificatePinningValidator.pinnedSPKIHashes.isEmpty else { return .shared }
        let delegate = PinnedURLSessionDelegate(validator: certificatePinningValidator)
        return URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)
    }()

    lazy var secureStore: SecureStoreActor = SecureStoreActor(crypto: cryptoService)

    lazy var accountsRepository: any AccountsRepositorying = {
        if let rest = supabaseREST {
            return CachedAccountsRepository(live: LiveAccountsRepository(rest: rest), cache: cacheStore)
        }
        return MockAccountsRepository(store: secureStore)
    }()
    lazy var transactionsRepository: any TransactionsRepositorying = {
        let base: any TransactionsRepositorying = {
            if let rest = supabaseREST {
                return CachedTransactionsRepository(live: LiveTransactionsRepository(rest: rest), cache: cacheStore)
            }
            return MockTransactionsRepository(store: secureStore)
        }()
        // Opt-in durable SwiftData offline store (FINVAULT_OFFLINE=1 / -offlineStore).
        // Default behaviour is unchanged: when the flag is off, `base` is returned as-is.
        return useOfflineStore
            ? OfflineTransactionsRepository(remote: base, store: offlineTransactionsStore) as any TransactionsRepositorying
            : base
    }()
    lazy var auditLogRepository: any AuditLogRepositorying = MockAuditLogRepository(store: secureStore)

    /// Billers migrated to Supabase PostgREST. Other 14 repos still mock pending migration.
    lazy var billersRepository: any BillersRepositorying = {
        if let rest = supabaseREST {
            return CachedBillersRepository(live: LiveBillersRepository(rest: rest), cache: cacheStore)
        }
        return MockBillersRepository()
    }()
    
    lazy var beneficiariesRepository: any BeneficiariesRepositorying = {
        if let rest = supabaseREST {
            return CachedBeneficiariesRepository(live: LiveBeneficiariesRepository(rest: rest), cache: cacheStore)
        }
        return MockBeneficiariesRepository()
    }()
    lazy var offersRepository: any OffersRepositorying = {
        if let rest = supabaseREST {
            return CachedOffersRepository(live: LiveOffersRepository(rest: rest), cache: cacheStore)
        }
        return MockOffersRepository()
    }()

    lazy var notificationsStore: NotificationsStore = NotificationsStore(seed: MockNotificationsRepository.seed())
    lazy var notificationsRepository: any NotificationsRepositorying = {
        if let rest = supabaseREST {
            return CachedNotificationsRepository(live: LiveNotificationsRepository(rest: rest), cache: cacheStore)
        }
        return MockNotificationsRepository(store: notificationsStore)
    }()

    lazy var cardsRepository: any CardsRepositorying = {
        if let rest = supabaseREST {
            return CachedCardsRepository(live: LiveCardsRepository(rest: rest), cache: cacheStore)
        }
        return MockCardsRepository()
    }()
    lazy var statementsRepository: any StatementsRepositorying = {
        if let rest = supabaseREST {
            return CachedStatementsRepository(live: LiveStatementsRepository(rest: rest), cache: cacheStore)
        }
        return MockStatementsRepository()
    }()
    lazy var mandatesRepository: any MandatesRepositorying = {
        if let rest = supabaseREST {
            return CachedMandatesRepository(live: LiveMandatesRepository(rest: rest), cache: cacheStore)
        }
        return MockMandatesRepository()
    }()

    lazy var sipsRepository: any SIPsRepositorying = {
        if let rest = supabaseREST {
            return CachedSIPsRepository(live: LiveSIPsRepository(rest: rest), cache: cacheStore)
        }
        return MockSIPsRepository()
    }()
    lazy var goalsRepository: any GoalsRepositorying = {
        if let rest = supabaseREST {
            return CachedGoalsRepository(live: LiveGoalsRepository(rest: rest), cache: cacheStore)
        }
        return MockGoalsRepository()
    }()
    lazy var portfolioRepository: any PortfolioRepositorying = {
        if let rest = supabaseREST {
            return CachedPortfolioRepository(
                live: LivePortfolioRepository(
                    holdings: holdingsRepository,
                    sips: sipsRepository,
                    goals: goalsRepository,
                    rest: rest
                ),
                cache: cacheStore
            )
        }
        return MockPortfolioRepository()
    }()
    lazy var holdingsRepository: any HoldingsRepositorying = {
        if let rest = supabaseREST {
            return CachedHoldingsRepository(live: LiveHoldingsRepository(rest: rest, sips: sipsRepository), cache: cacheStore)
        }
        return MockHoldingsRepository(sips: MockSIPsRepository.seed())
    }()

    lazy var userProfileRepository: any UserProfileRepositorying = {
        if let rest = supabaseREST {
            return CachedUserProfileRepository(live: LiveUserProfileRepository(rest: rest), cache: cacheStore)
        }
        return MockUserProfileRepository()
    }()
    lazy var addressesRepository: any AddressesRepositorying = {
        if let rest = supabaseREST {
            return CachedAddressesRepository(live: LiveAddressesRepository(rest: rest), cache: cacheStore)
        }
        return MockAddressesRepository()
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

    // MARK: - Spending Insights (feat/insights)
    func makeLoadSpendingInsightsUseCase() -> any LoadSpendingInsightsUseCasing {
        LoadSpendingInsightsUseCase(
            transactionsRepository: transactionsRepository,
            accountsRepository: accountsRepository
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

    /// Prefers the server-mediated `ai-analyze` Edge Function (no AI key on device) whenever Supabase
    /// is configured; falls back to the on-device provider only when it isn't.
    lazy var aiProvider: any AIProviding = {
        if let url = BackendKeys.supabaseURL, !BackendKeys.supabaseAnonKey.isEmpty {
            let authSession = supabaseAuthSession
            return SupabaseAIProvider(
                supabaseURL: url,
                anonKey: BackendKeys.supabaseAnonKey,
                accessTokenProvider: authSession.map { authSession in
                    { try await authSession.currentAccessToken() }
                },
                session: pinnedSession
            )
        }
        if APIKeys.perplexityAPIKey.isEmpty || APIKeys.perplexityAPIKey.contains("REPLACE_ME") {
            Logger.app.warning("No Supabase + no PERPLEXITY_API_KEY — AI features unavailable.")
        }
        return PerplexityProvider(apiKey: APIKeys.perplexityAPIKey)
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

    // MARK: - SmartSearch (AI NL transaction search via Claude tool-use)
    func makeSmartSearchViewModel() -> SmartSearchViewModel {
        let key = APIKeys.claudeAPI
        if key.isEmpty || key.contains("REPLACE_ME") {
            print("⚠️ CLAUDE_API_KEY not configured - add it to your xcconfig secrets file")
        }
        let client = ClaudeToolUseClient(apiKey: key)
        return SmartSearchViewModel(
            client: client,
            transactionsRepository: transactionsRepository,
            accountsRepository: accountsRepository
        )
    }
    // MARK: - End SmartSearch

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
    lazy var authUserStore: any AuthUserStoring = MockAuthUserStore()
    lazy var tokenProvider: any TokenProviding = {
        if let authSession = supabaseAuthSession { return authSession }
        return MockTokenProvider()
    }()
    lazy var signInUseCase: any SignInUseCasing = {
        if let authSession = supabaseAuthSession { return SupabaseEmailPasswordSignIn(session: authSession) }
        return MockSignInUseCase()
    }()
    lazy var signUpUseCase: any SignUpUseCasing = {
        if let session = supabaseAuthSession { return SupabaseEmailPasswordSignUp(session: session) }
        return MockSignUpUseCase()
    }()
    lazy var resetPasswordUseCase: any ResetPasswordUseCasing = {
        if let session = supabaseAuthSession { return SupabasePasswordReset(session: session) }
        return MockResetPasswordUseCase()
    }()
    /// iOS OAuth client from `FintechVault-iOS-Google.plist` (bundle `com.ajaygirolkar.fintechvault`).
    /// A client ID is public, so it's safe to embed; the matching secret lives only server-side and is
    /// not needed for the native `id_token` flow.
    static let googleIOSClientID = "195306054091-s0bhsulnaf9a702gecqt5akk89ugcapu.apps.googleusercontent.com"

    /// Native Google (`GIDSignIn` → Supabase `id_token`) funnels the JWT into `supabaseAuthSession` so
    /// PostgREST is live immediately; Apple stays on the iOSKit stack. Falls back to the iOSKit stack /
    /// mock when Supabase keys are absent.
    lazy var socialAuthService: any SocialAuthServicing = {
        guard let stack = supabaseAuthStack else { return MockSocialAuthService() }
        guard let session = supabaseAuthSession else { return stack.socialAuthService }
        return GoogleSocialAuthService(
            session: session,
            appleFallback: stack.socialAuthService,
            clientID: Self.googleIOSClientID
        )
    }()
    lazy var phoneAuthService: any PhoneAuthServicing = {
        if let stack = supabaseAuthStack { return stack.phoneAuthService }
        return MockPhoneAuthService()
    }()
    lazy var emailLinkAuthService: any EmailLinkAuthServicing = {
        if let stack = supabaseAuthStack { return stack.emailLinkAuthService }
        return MockEmailLinkAuthService()
    }()

    func handleAuthCallback(url: URL) async throws -> AuthUser? {
        guard let stack = supabaseAuthStack else { return nil }
        return try await stack.completeMagicLinkSignIn(with: url)
    }
}
