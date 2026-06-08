# FinVault — Progress & Documentation TODOs

> ⚠️ **ARCHIVED / STALE — do not treat as current state.** Documentation TODOs for an earlier
> pre-Supabase data layer (APIClient/Endpoint/JSONMockLoader/Live Repositories) that no longer
> matches the app. Current source of truth: [README.md](README.md) + [REQUIREMENTS.md](REQUIREMENTS.md);
> backend: [BACKEND_TODO.md](BACKEND_TODO.md). Kept for history only.

## Data Layer Documentation (pending — 2026-04-29)

### Networking
- [ ] Document `APIClient.swift` — async/await HTTP client design, request/response flow
- [ ] Document `Endpoint.swift` — protocol definition, how endpoints conform
- [ ] Document `APIError.swift` — error cases, mapping strategy
- [ ] Document `JSONMockLoader.swift` — mock strategy, how fixture files are resolved

### Endpoints
- [ ] `AccountsEndpoint.swift` — paths, methods, request/response types
- [ ] `CardsEndpoint.swift`
- [ ] `NotificationsEndpoint.swift`
- [ ] `PaymentsEndpoint.swift`
- [ ] `PortfolioEndpoint.swift`
- [ ] `ProfileEndpoint.swift`
- [ ] `TransactionsEndpoint.swift`

### Live Repositories (15)
- [ ] Document each `Live*Repository.swift` — which protocol it fulfills, mock vs live data source
  - LiveAccountsRepository, LiveAddressesRepository, LiveBeneficiariesRepository
  - LiveBillersRepository, LiveCardsRepository, LiveGoalsRepository
  - LiveHoldingsRepository, LiveMandatesRepository, LiveNotificationsRepository
  - LiveOffersRepository, LivePortfolioRepository, LiveSIPsRepository
  - LiveStatementsRepository, LiveTransactionsRepository, LiveUserProfileRepository

### JSON Fixtures (44 files)
- [ ] Document fixture naming convention and account IDs used (11111111, 22222222, 33333333)
- [ ] Document which domain each fixture covers
- [ ] Note: `empty_response.json` used for mutation responses (upsert/create)

### Domain Entities (modified)
- [ ] Document changes in `WealthEntities.swift` (+66 lines — largest change)
- [ ] Document Codable conformance additions across:
  - Account.swift, AccountsEntities.swift, AppNotification.swift
  - BalancePoint.swift, Beneficiary.swift, Offer.swift
  - PaymentsEntities.swift, ProfileEntities.swift, SavedBill.swift
  - Transaction.swift

### DI
- [ ] Document `AppContainer.swift` — which Live repos are wired, injection pattern used
