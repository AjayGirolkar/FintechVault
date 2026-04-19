---
name: finvault-conventions
description: Load this whenever writing, reviewing, or scaffolding Swift code in the FinVault project. It encodes architecture (MVVM + Coordinator), iOS 17+ conventions, security-layer patterns (Keychain ACL, CryptoKit, pinning), error model, logging, testing, and file templates so you don't re-derive them each turn. Use on any request that touches .swift files, adds a feature/screen/use case/repository, or adds a security-layer component.
---

# FinVault Conventions

Portfolio-grade iOS 17+ fintech demo. Reviewers audit this code — consistency matters. REQUIREMENTS.md is the source of truth; this skill is the day-to-day operating manual.

## 1. Stack (non-negotiable)

- **iOS 17.0+**, Swift 5.9+, Xcode 15+.
- **SwiftUI-first**, UIKit only where SwiftUI is still weak.
- **`@Observable` macro** (never `ObservableObject` / `@Published`).
- **Swift Concurrency** everywhere — `async/await`, `actor` for shared mutable state. No Combine, no GCD.
- **Apple frameworks only.** No third-party runtime deps. SwiftLint is dev-time only.
- **SwiftData** for persistence (encrypted-at-rest via `CryptoService` on the value side).
- **Swift Charts** for the dashboard/account-detail graphs.

## 2. Architecture

### Layers (strict dependency rule: downstream layers must not import upstream layers)

```
Presentation  →  Domain  ←  Data
(SwiftUI/VM)    (protocols,   (concrete repos,
                 entities,    networking,
                 use cases)   security, fixtures)
```

- **Domain** imports nothing but Foundation. No UIKit, no SwiftUI, no SwiftData, no URLSession.
- **Data** implements Domain repository protocols; owns Keychain / CryptoKit / URLSession / SwiftData.
- **Presentation** calls Domain use cases (never Data directly). ViewModels are `@Observable`.

### MVVM + Coordinator

- `AppCoordinator` owns the root `NavigationStack` and a `Route` enum.
- Sub-coordinators for modal flows (Transfer, Settings).
- ViewModels never import SwiftUI navigation types; they emit intents via injected closures.
- Views are thin — only layout + binding. Logic lives in the ViewModel.

### DI

Hand-rolled `AppContainer` (`@MainActor final class`, ~50 LOC). Lazy-resolved factory closures. Init-injection downstream; no property wrappers. Protocol-only public surface — every collaborator is substitutable.

## 3. Folder layout

```
FinVault/FinVault/
├── App/              FinVaultApp, AppCoordinator, Route
├── DI/               AppContainer
├── Domain/           Entities, Errors, Repositories (protocols), UseCases
├── Data/             Repositories (impls), Networking, Security, Persistence, Fixtures
├── Presentation/     One folder per screen: Splash, Onboarding, Unlock, Dashboard,
│                     AccountDetail, Transfer, Settings, plus Common/
├── Shared/           Logger, Money, Formatters, Haptics
└── Resources/        Assets.xcassets
```

One feature folder = View(s) + ViewModel + optional `Route`.

## 4. Code style

### Hard rules

- **Zero `print`.** Use `os.Logger`. SwiftLint enforces.
- **Zero force-unwraps** in non-test code. `guard let` / `if let` / typed optionals only. `fatalError` OK in `ModelContainer` bootstrap.
- **Zero implicit unwraps.** No `String!`.
- **No singletons** except `Logger`. Everything else is injected.
- **Typed errors** via `VaultError`. No `throws` without a typed description path.
- **Actors** for shared mutable security state (`SecureStoreActor`). `@MainActor` on UI-touching types.

### Naming

- Types: `PascalCase`. Protocols end with `-ing` (`BiometricAuthenticating`) or describe capability (`KeychainService`).
- Test doubles: `Stub*`, `Mock*`, `Fake*` — prefer `Stub` for preset returns, `Mock` for verification.
- ViewModel type: `<Screen>ViewModel` (e.g., `DashboardViewModel`).
- Files: one primary type per file, file name matches the type.

### Comments

Default to none. Only write a comment when the *why* is non-obvious (regulatory constraint, workaround for a specific radar, subtle invariant). Never describe *what* the code does.

## 5. Error model — `VaultError`

Single typed enum conforming to `LocalizedError`. Nested failure enums per domain:

```swift
enum VaultError: LocalizedError {
    case biometric(BiometricFailure)
    case keychain(KeychainFailure)
    case crypto(CryptoFailure)
    case attestation(AttestationFailure)
    case network(NetworkFailure)
    case validation(ValidationFailure)
    case transfer(TransferFailure)
}
```

`errorDescription` returns a user-safe string; `failureReason` holds the technical cause (for logging). Presentation never unwraps the nested case — it renders via `ErrorView` with a retry affordance.

## 6. Logging

```swift
extension Logger {
    static let app      = Logger(subsystem: subsystem, category: "app")
    static let security = Logger(subsystem: subsystem, category: "security")
    static let network  = Logger(subsystem: subsystem, category: "network")
    static let data     = Logger(subsystem: subsystem, category: "data")
    static let ui       = Logger(subsystem: subsystem, category: "ui")
    private static let subsystem = "com.ajaygirolkar.fintechvault"
}
```

Log at the boundary (entry/exit of a use case, at each security op). Never log PII, amounts, tokens, keys. Use `privacy: .private` or `.sensitive` for any user-scoped field.

## 7. Security layer — the audit surface

### KeychainService

- `Protection` enum abstracts `kSecAttrAccessible*` + `SecAccessControl`:
  - `.whenPasscodeSetThisDeviceOnly` → `kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly`
  - `.biometricCurrentSet` → `SecAccessControl` with `.biometryCurrentSet` + `.devicePasscode` fallback
- Error mapping: `errSecItemNotFound` → `.itemNotFound`, `errSecDuplicateItem` → `.duplicate`, `errSecAuthFailed` → `.authFailed`, else `.unhandled(OSStatus)`.
- Thread-safe via dispatch queue or actor.

### BiometricAuthenticator

- Wraps `LAContext` behind `BiometricAuthenticating` protocol.
- `LAPolicy.deviceOwnerAuthenticationWithBiometrics` primary; `deviceOwnerAuthentication` for passcode fallback.
- 3-strike lockout for 30 s. Counter persists in Keychain (survives restart).
- Inject `LAContextProviding` so tests run on simulator without a real context.

### CryptoService

- AES-GCM via CryptoKit.
- `seal(_:) -> Data` returns `nonce‖ciphertext‖tag` combined blob.
- `open(_:) throws` maps `CryptoKit.CryptoKitError.authenticationFailure` → `.crypto(.authenticationFailed)`.
- Symmetric key in Keychain under biometric ACL.
- `rotateKey()` re-encrypts all persisted records + emits audit event.

### AppAttestService

- `DCAppAttestService` wrapper. On cold launch: generate key → attest → stubbed verifier.
- Simulator / unsupported device: log once, set `AttestationResult.degraded`, boot normally.
- `assertion(for:)` for sensitive ops (transfer submit).

### Networking + SPKI pinning

- `CertificatePinningValidator` is the pure logic (takes `SecTrust`, returns decision). Unit-tested with fixture certs.
- `PinnedURLSessionDelegate` bridges `URLAuthenticationChallenge` → validator.
- Pin set: primary + backup SPKI hashes bundled in `Data/Networking/pinned_spki.json`.
- No `SecTrustEvaluate` bypasses. Ever.

## 8. Persistence

- **SwiftData** `@Model` types live in `Data/Persistence/Models/`.
- **Actor-isolated access** via `SecureStoreActor` — all reads/writes go through the actor.
- **Field-level encryption**: store AES-GCM sealed blobs in the SwiftData field; decrypt on read. Never store plaintext PII or amounts.
- **Audit log**: append-only, cap 200 entries (show last 20 in Settings).

## 9. Testing

- Unit tests under `FinVaultTests/<Layer>/<Feature>Tests.swift`.
- Use XCTest (`XCTestCase`). `async` test methods OK.
- Target coverage:
  - Security layer (Data/Security + CertificatePinningValidator): **≥70%**
  - Domain use cases: happy path + every rejection path
- **One XCUITest** for the flagship flow (unlock → transfer → success). Biometric + App Attest faked via launch-arg-gated protocol substitution (`-uiTest -fakeBiometricSuccess`).
- Tests must run on stock iOS 17 simulator — no physical-device dependency.

## 10. Fixtures & repositories

- Each repository ships two impls: `Mock<Name>Repository` (bundled JSON) and `Remote<Name>Repository` (networked).
- Selection via launch arg `-useRemoteRepo`.
- JSON fixtures live in `Data/Fixtures/` and are bundled in the app target.

## 11. File templates

### SwiftUI screen template (View + ViewModel)

```swift
// Presentation/<Screen>/<Screen>View.swift
import SwiftUI

struct <Screen>View: View {
    @Bindable var viewModel: <Screen>ViewModel

    var body: some View {
        content
            .navigationTitle("…")
            .task { await viewModel.onAppear() }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading: LoadingView()
        case .empty:   EmptyStateView()
        case .loaded(let data): /* … */
        case .error(let error): ErrorView(error: error, retry: { Task { await viewModel.onAppear() } })
        }
    }
}
```

```swift
// Presentation/<Screen>/<Screen>ViewModel.swift
import Observation

@Observable
@MainActor
final class <Screen>ViewModel {
    enum State { case loading, empty, loaded(<Data>), error(VaultError) }
    private(set) var state: State = .loading

    private let useCase: <UseCase>ing
    private let onNavigate: (<Route>) -> Void

    init(useCase: <UseCase>ing, onNavigate: @escaping (<Route>) -> Void) {
        self.useCase = useCase
        self.onNavigate = onNavigate
    }

    func onAppear() async {
        state = .loading
        do {
            let data = try await useCase.execute()
            state = data.isEmpty ? .empty : .loaded(data)
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.validation(.unknown))
        }
    }
}
```

### Use case template

```swift
// Domain/UseCases/<Name>UseCase.swift
protocol <Name>UseCasing: Sendable {
    func execute(/* inputs */) async throws -> <Output>
}

struct <Name>UseCase: <Name>UseCasing {
    let repository: <Repo>ing
    func execute(/* inputs */) async throws -> <Output> {
        // domain rules, validation, repository orchestration
    }
}
```

### Repository protocol template

```swift
// Domain/Repositories/<Name>Repository.swift
protocol <Name>Repositorying: Sendable {
    func fetchAll() async throws -> [<Entity>]
}
```

### Security service test template

```swift
// FinVaultTests/Security/<Service>Tests.swift
import XCTest
@testable import FinVault

final class <Service>Tests: XCTestCase {
    func test_<behavior>_<condition>() async throws {
        // Given
        // When
        // Then
    }
}
```

## 12. When scaffolding — default process

1. Create Domain protocol + entity first.
2. Create Data impl (Mock first, then Remote if needed).
3. Wire in `AppContainer`.
4. Create ViewModel (+ State enum).
5. Create View consuming `@Bindable` ViewModel.
6. Hook into `AppCoordinator` via `Route`.
7. Add unit tests for the use case / service.
8. Verify build + tests on iOS 17 simulator.

## 13. What NOT to do

- ❌ `ObservableObject` / `@Published` / `ObservedObject` / `StateObject`
- ❌ `Combine` publishers in new code
- ❌ `print`, `NSLog`
- ❌ Force-unwraps in non-test code
- ❌ Singletons (except `Logger`)
- ❌ Third-party SPM/CocoaPods deps (SwiftLint is the only exception — dev-time only)
- ❌ UIKit when SwiftUI suffices
- ❌ Storing plaintext secrets, tokens, amounts, or PII anywhere
- ❌ `SecTrustEvaluate`-style pinning bypasses
- ❌ Raw `Error` bubbling to Views — always map to `VaultError`

## 14. Reference project

`/Users/ajaygirolkar/Documents/iOS Development/ReferenceiOSProject/ReferenceiOSProject/FinTrackPro` is a reference for *patterns*, not a source of code. It's Firebase-coupled and `ObservableObject`-era. Cherry-picked ports documented in the plan file; everything else is rewritten.
