---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# Use cases

> **TL;DR** — `Domain/UseCases/` is 36 files holding ~40 use case types — every business action the app can take. Each is a `struct *UseCase` with a sibling `protocol *UseCasing: Sendable`. Construction injects repositories and security services; `execute(...)` performs the action. The pattern is consistent: validate → re-authenticate → optionally App-Attest → call repository → emit audit log → return result. Two gating gaps stand out today: `RechargeUseCase` and `RequestMoneyUseCase` move money but skip App Attest; `RotateKeyUseCase` rotates encryption keys without any biometric gate.

## Concept

A use case (a.k.a. interactor) is the **unit of business intent**. One use case = one verb. "Submit transfer." "Reveal card PAN." "Pause SIP." It composes repositories + services into a single coherent operation, then returns a typed result or throws.

The shape:

```swift
protocol DoTheThingUseCasing: Sendable {
    func execute(...) async throws -> Result
}

struct DoTheThingUseCase: DoTheThingUseCasing {
    let repoA: any RepoAing
    let repoB: any RepoBing
    let security: any SecurityThing

    func execute(...) async throws -> Result { … }
}
```

The protocol exists for two reasons: **substitutability in tests** (a stub conforms) and **clarity at injection sites** (the ViewModel depends on `any *UseCasing`, not the concrete struct).

## Why it matters

- **The Domain becomes a list of verbs**, browsable in `Domain/UseCases/`. New contributors orient by reading file names alone.
- **Cross-cutting policy lives in one place per verb.** Re-auth, attest, audit, error mapping — all expressed in the use case body, not scattered across ViewModels.
- **ViewModels stay thin.** A `TransferReviewViewModel.confirmTransfer()` is two lines: `try await submitTransfer.execute(request)` plus state transition. No security or audit code in the View layer.
- **Test surface is tight.** Stub two protocols, assert one return value. No real keychain, no real biometrics, no actor.

## In FinVault

### File-by-file inventory

36 use case files. Some files contain multiple use case types (e.g. `ManageSIPUseCase.swift` holds `PauseSIPUseCase`, `ResumeSIPUseCase`, `CancelSIPUseCase`). Grouped by responsibility:

#### Read paths — no auth gate (15 use cases)

These compose repository fetches into a screen-shaped value. No biometric, no attest.

| File | Use case | Returns |
|---|---|---|
| [`LoadDashboardUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/LoadDashboardUseCase.swift) | `LoadDashboardUseCase` | `DashboardSnapshot` |
| [`LoadHomeSnapshotUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/LoadHomeSnapshotUseCase.swift) | `LoadHomeSnapshotUseCase` | `HomeSnapshot` |
| [`LoadAccountsOverviewUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/LoadAccountsOverviewUseCase.swift) | `LoadAccountsOverviewUseCase` | `AccountsOverview` |
| [`LoadAccountDetailUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/LoadAccountDetailUseCase.swift) | `LoadAccountDetailUseCase` | account + recent txns |
| [`LoadCardDetailUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/LoadCardDetailUseCase.swift) | `LoadCardDetailUseCase` | `CardDetail` |
| [`LoadStatementsUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/LoadStatementsUseCase.swift) | `LoadStatementsUseCase` | `[Statement]` |
| [`LoadPortfolioUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/LoadPortfolioUseCase.swift) | `LoadPortfolioUseCase` | `PortfolioSnapshot` |
| [`LoadHoldingsForClassUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/LoadHoldingsForClassUseCase.swift) | `LoadHoldingsForClassUseCase` | `[Holding]` |
| [`LoadHoldingDetailUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/LoadHoldingDetailUseCase.swift) | `LoadHoldingDetailUseCase` | `HoldingDetail` |
| [`ManageGoalUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/ManageGoalUseCase.swift) | `LoadGoalsUseCase`, `UpsertGoalUseCase` | `[FinancialGoal]`, `Void` |
| [`LoadProfileUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/LoadProfileUseCase.swift) | `LoadProfileUseCase` | profile + addresses + payees |
| [`LoadTransactionHistoryUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/LoadTransactionHistoryUseCase.swift) | `LoadTransactionHistoryUseCase` | `[PaymentReceipt]` |
| [`SearchTrainsUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/SearchTrainsUseCase.swift) | `SearchTrainsUseCase` | `[TrainOption]` |
| [`SearchFlightsUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/SearchFlightsUseCase.swift) | `SearchFlightsUseCase` | `[FlightOption]` |
| [`ScanQRUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/ScanQRUseCase.swift) | `ScanQRUseCase` | `UPIPrefill?` |

#### Money-moving — biometric + App Attest gated (5)

The canonical pattern. These four (and `BookFlight`) all gate the same way.

| File | Use case | Re-auth | Attest | Audit |
|---|---|---|---|---|
| [`SubmitTransferUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/SubmitTransferUseCase.swift) | `SubmitTransferUseCase` | ✓ | ✓ | `transferSucceeded` / `transferFailed` |
| [`PayViaUPIUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/PayViaUPIUseCase.swift) | `PayViaUPIUseCase` | ✓ | ✓ | `upiPayment` |
| [`PayBillUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/PayBillUseCase.swift) | `PayBillUseCase` | ✓ | ✓ | `billPayment` |
| [`BookTrainUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/BookTrainUseCase.swift) | `BookTrainUseCase` | ✓ | ✓ | `travelBooking` |
| [`BookFlightUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/BookFlightUseCase.swift) | `BookFlightUseCase` | ✓ | ✓ | `travelBooking` |

#### Money-moving — biometric only, **App Attest missing** (2 — gap)

| File | Use case | Re-auth | Attest | Audit |
|---|---|---|---|---|
| [`RechargeUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/RechargeUseCase.swift) | `RechargeUseCase` | ✓ | **✗** | `rechargePurchase` |
| [`RequestMoneyUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/RequestMoneyUseCase.swift) | `RequestMoneyUseCase` | ✓ | **✗** | `collectRequest` |

`RechargeUseCase.execute(planID:phone:sourceAccountID:)` debits an account. The cohort it most resembles (`PayBillUseCase`, `PayViaUPIUseCase`) takes both biometric and App Attest. The omission appears unintentional. ROADMAP-worthy.

`RequestMoneyUseCase` does not debit but does originate a transaction with monetary intent on a verified VPA. Inclusion in attest scope is at least defensible.

#### Sensitive reveals — biometric gated (2)

| File | Use case | Action |
|---|---|---|
| [`RevealCardPANUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/RevealCardPANUseCase.swift) | `RevealCardPANUseCase` | reveal full card PAN |
| [`RevealSensitiveFieldUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/RevealSensitiveFieldUseCase.swift) | `RevealSensitiveFieldUseCase` | reveal PAN/Aadhaar plaintext |

Both call `biometricAuthenticator.authenticate(reason:)` then audit-log a `cardPANRevealed` / `aadhaarRevealed` event.

#### Mutations — biometric gated (10)

| File | Use cases | Audit kind |
|---|---|---|
| [`UpdateProfileUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/UpdateProfileUseCase.swift) | `UpdateProfileUseCase` | `profileEdited` |
| [`UpsertAddressUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/UpsertAddressUseCase.swift) | `UpsertAddressUseCase` | `addressEdited` |
| [`ManageBeneficiariesUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/ManageBeneficiariesUseCase.swift) | `ManageBeneficiariesUseCase` | `beneficiaryAdd` / `beneficiaryRemoved` |
| [`CreateAutopayMandateUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/CreateAutopayMandateUseCase.swift) | `CreateAutopayMandateUseCase` | `autopayCreated` |
| [`RevokeAutopayMandateUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/RevokeAutopayMandateUseCase.swift) | `RevokeAutopayMandateUseCase` | `autopayRevoked` |
| [`ManageSIPUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/ManageSIPUseCase.swift) | `PauseSIPUseCase`, `ResumeSIPUseCase`, `CancelSIPUseCase` | `sipPaused` / `sipResumed` / `sipCancelled` |
| [`ManageGoalUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/ManageGoalUseCase.swift) | `DeleteGoalUseCase` | `goalDeleted` |
| [`UpdatePaymentPreferencesUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/UpdatePaymentPreferencesUseCase.swift) | `UpdatePaymentPreferencesUseCase` | `paymentLimitsChanged` |
| [`DeleteAccountUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/DeleteAccountUseCase.swift) | `DeleteAccountUseCase` | `accountDeletionRequested` |
| [`ExportDataUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/ExportDataUseCase.swift) | `ExportDataUseCase` | `dataExportRequested` |

#### Auth & lifecycle (3)

| File | Use case | Audit |
|---|---|---|
| [`UnlockUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/UnlockUseCase.swift) | `UnlockUseCase` | `biometricUnlockSucceeded` / `biometricUnlockFailed` |
| [`OTPUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/OTPUseCase.swift) | `OTPUseCase` (issue/verify) | none |
| [`RotateKeyUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/RotateKeyUseCase.swift) | `RotateKeyUseCase` | `keyRotated` |

#### Bills (1 read-only)

| File | Use case | Returns |
|---|---|---|
| [`PayBillUseCase.swift`](../../FinVault/FinVault/Domain/UseCases/PayBillUseCase.swift) | `FetchBillUseCase` | `BillFetchResult` |

(Same file as `PayBillUseCase`. Read action; no gating.)

### The canonical body: `SubmitTransferUseCase.execute`

Reproduced from [SubmitTransferUseCase.swift:49-105](../../FinVault/FinVault/Domain/UseCases/SubmitTransferUseCase.swift#L49-L105):

```swift
func execute(_ request: TransferRequest) async throws -> TransferReceipt {
    do {
        try await biometricAuthenticator.authenticate(reason: "Authorize this transfer")
    } catch {
        try? await auditLog.append(.init(
            id: UUID(), timestamp: Date(),
            kind: .transferFailed, outcome: .failure,
            detail: "Re-auth denied"
        ))
        throw VaultError.transfer(.reauthRequired)
    }

    let payload = try JSONEncoder().encode(TransferAssertionPayload(request: request))
    _ = try? await appAttestService.assertion(for: payload)

    let accounts = try await accountsRepository.fetchAccounts()
    try validate(request, accounts: accounts)

    do {
        try await accountsRepository.applyTransfer(
            from: request.sourceID,
            to: request.destinationID,
            amount: request.amount
        )
    } catch {
        try? await auditLog.append(.init(
            id: UUID(), timestamp: Date(),
            kind: .transferFailed, outcome: .failure,
            detail: "applyTransfer threw"
        ))
        throw VaultError.transfer(.persistFailed)
    }

    let txn = Transaction(…)
    try await transactionsRepository.append(txn)
    try await auditLog.append(.init(kind: .transferSucceeded, …))
    return TransferReceipt(…)
}
```

Six phases:

1. **Re-auth.** `biometricAuthenticator.authenticate` throws on user cancel / lockout. The catch branch audit-logs the failure but uses `try?` — best-effort; we never want a logging failure to mask the real error.
2. **Attestation.** `appAttestService.assertion(for:)` is best-effort (`try?`). Today's stub returns `.degraded` under UI tests; a real backend would refuse a transfer if the assertion is missing or invalid. The hook is in place.
3. **Snapshot fetch.** Pull current `accounts` to validate amount-vs-balance against fresh state, not the form-time snapshot. Prevents stale-balance double-spend if the user opened the screen twenty minutes ago.
4. **Validate.** Pure function over the request + the fresh snapshot. Throws typed `VaultError.validation(...)`.
5. **Persist.** Repository's `applyTransfer` is the only mutating call. Wrapped in catch that translates any underlying error to `VaultError.transfer(.persistFailed)` — the call site never sees raw repo errors.
6. **Audit.** Success goes to the audit log with a redacted txn-id prefix. The detail is short, non-PII, and survives in the encrypted audit log.

### What use cases are not allowed to do

- **Hold a `URLSession`, `KeychainService`, or `Foundation` networking type directly.** Those go through repositories or security services.
- **Hold UI state.** The result of `execute(...)` is a value or a throw. ViewModels turn that into UI state.
- **Touch `@MainActor`.** Use cases are `Sendable` and run wherever the caller schedules them. The `@MainActor` wrap happens in the calling ViewModel.
- **Cache.** A use case is stateless. Caching policy belongs to the repository or a future cache layer.

### `validate` co-located with `execute`

`SubmitTransferUseCase` exposes `func validate(...) throws` separately for the form layer to call eagerly:

```swift
protocol SubmitTransferUseCasing: Sendable {
    func validate(_ request: TransferRequest, accounts: [Account]) throws
    func execute(_ request: TransferRequest) async throws -> TransferReceipt
}
```

The form view runs `validate` on every text change (or on review-screen mount) to disable/enable the confirm button without requiring a re-auth. `execute` re-runs the same validation against a fresh accounts snapshot. The dual surface is intentional.

## Best practices observed

- **One verb per use case.** No "TransferOrPayBillUseCase" hybrids.
- **`*UseCasing` protocol + `*UseCase` struct** consistent across all 36+ types.
- **Re-auth → audit-on-failure → throw typed error** template in every gated use case.
- **Best-effort audit** with `try?` so a logger failure cannot mask the primary error.
- **Validation lifted into a separate method** when needed by both form and execute paths (`SubmitTransferUseCase`).

## Pitfalls

- **`RechargeUseCase` lacks App Attest** despite being a money-out path. Compare to `PayViaUPIUseCase` / `PayBillUseCase`. ROADMAP gap.
- **`RequestMoneyUseCase` lacks App Attest** even though it originates a financial intent. ROADMAP gap.
- **`RotateKeyUseCase` has no biometric gate.** `cryptoService.rotateKey()` is called and an audit event is appended — but anyone with control of a momentarily-unlocked app can trigger key rotation. Re-auth should be mandatory. ROADMAP-worthy.
- **`DeleteAccountUseCase.fetchBlockingDues()` returns a hardcoded fixture** (`"HDFC Credit card ₹12,340"`). Acceptable as scaffold, but easy to miss when wiring real impls.
- **Stage cancellation gap** (already in ROADMAP P2 #30) — multi-stage use cases don't call `Task.checkCancellation()` between phases. If the View dismisses while step 3 is running, the rest still completes.
- **`LoadDashboardUseCase` is sequential** — fetches accounts, then net worth history. With async let it would shave one round-trip when the impls are concurrency-safe. (Note: `LoadHomeSnapshotUseCase` already uses `async let` correctly — earlier ROADMAP entry was about `LoadDashboard`, not `LoadHomeSnapshot`.)

## TODO

- ROADMAP P0 — add App Attest to `RechargeUseCase`, `RequestMoneyUseCase`. Match `PayViaUPIUseCase` template.
- ROADMAP P0 — add biometric re-auth gate to `RotateKeyUseCase` before `cryptoService.rotateKey()` runs.
- ROADMAP P1 — wire real impl behind `DeleteAccountUseCase.fetchBlockingDues()`. Hardcoded fixture is a footgun.
- See [03-Concurrency/03-task-cancellation.md](../03-Concurrency/03-task-cancellation.md) — stage-cancel gap.
- See [03-Concurrency/01-async-await.md](../03-Concurrency/01-async-await.md) — `LoadDashboardUseCase` async let opportunity.

## See also

- [02-repository-protocols.md](./02-repository-protocols.md) — what use cases consume.
- [01-Architecture/02-mvvm-coordinator.md](../01-Architecture/02-mvvm-coordinator.md) — ViewModels invoke use cases via `AppContainer.make…()` factories.
- [02-Swift-Language/02-error-handling.md](../02-Swift-Language/02-error-handling.md) — how use cases throw `VaultError`.
- ROADMAP — gating-gap items.
