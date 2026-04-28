---
status: stable
last-updated: 2026-04-27
covers: 848a2ce
---

# Folder Structure

> **TL;DR** — FinVault is laid out as Clean Architecture would suggest: `App/` for the entry & root coordinator, `DI/` for the container, `Domain/` for pure-Swift business core, `Data/` for concrete repositories + security + networking + persistence, `Features/` for one folder per UI feature (each with its own ViewModels/Views/Coordinator), `Shared/` for cross-cutting utilities, `DesignSystem/` for tokens & components, `Resources/` for asset catalogs and `Info.plist` artefacts. Tests live as sibling targets `FinVaultTests/` and `FinVaultUITests/`.

## Repo top level

```
FintechVault/                                 # repo root
├── CLAUDE.md                                 # project-wide Claude instructions
├── REQUIREMENTS.md                           # high-level requirements gloss
├── Requirement/                              # canonical specs (architecture, data model, security, testing, roadmap, tabs)
├── Claude/                                   # Claude tooling / workflows
├── Documentation/                            # ← this directory; lives next to the Xcode project
└── FinVault/
    ├── FinVault.xcodeproj/
    ├── FinVault/                             # app target sources
    ├── FinVaultTests/                        # unit tests
    └── FinVaultUITests/                      # UI tests
```

## App target (`FinVault/FinVault/`)

```
FinVault/
├── App/                                      # @main entry + AppCoordinator
│   ├── FinVaultApp.swift                     # @main, scene-phase re-auth gate
│   └── AppCoordinator.swift                  # @Observable @MainActor, root Route enum
├── DI/
│   └── AppContainer.swift                    # lazy DI graph, factories, launch-arg switches
├── Domain/                                   # pure Swift, no UIKit/SwiftUI/Foundation-extras
│   ├── Entities/                             # 13 value types (Account, Transaction, Money via Shared/, AuditEvent, …)
│   ├── Repositories/                         # 19 protocols (the seam between Domain and Data)
│   ├── UseCases/                             # 25+ use cases — one struct per business operation
│   └── Errors/VaultError.swift               # exhaustive typed error tree
├── Data/                                     # concrete impls of Domain protocols
│   ├── Repositories/                         # 19 Mock*Repository types
│   ├── Security/                             # Keychain, biometrics, App Attest, CryptoKit
│   ├── Networking/                           # CertificatePinningValidator, PinnedURLSessionDelegate, RetryPolicy
│   ├── Persistence/                          # SecureStoreActor + Models/
│   └── Fixtures/                             # DemoSeed.swift + JSON
├── Features/                                 # 17 feature folders; each has Views/, ViewModels/, often Supporting/ or Models/ or Services/
│   ├── App-level flows: Splash, Onboarding, Auth, Unlock
│   ├── Root composition: RootTab (TabID + RootTabCoordinator + RootTabView)
│   ├── Tabs: HomeTab, WealthTab, TransactionsTab, AccountsTab, ProfileTab
│   ├── Inline screens: Dashboard, AccountDetail, Settings, Transfer, Payment
│   └── Common/                               # shared SwiftUI views: ActionTile, EmptyStateView, ErrorView, LoadingView, SectionHeader, PreviewSupport
├── Shared/                                   # cross-cutting utilities
│   ├── Logger+Subsystems.swift               # OSLog categories: app/security/network/data/ui
│   ├── Money.swift                           # currency value type
│   ├── UserPreferences.swift                 # @Observable wrapper around small bits of state
│   └── Haptics.swift
├── DesignSystem/                             # design tokens + reusable components
│   ├── FinColors.swift
│   ├── FinTypography.swift
│   ├── FinSpacing.swift
│   └── FinComponents.swift
├── Resources/                                # Info.plist, etc.
├── Assets.xcassets/                          # AppIcon + AccentColor
├── Secrets.Debug.xcconfig                    # gitignored; per recent commit 848a2ce
└── Secrets.Release.xcconfig                  # gitignored
```

## Test targets

```
FinVaultTests/
├── FinVaultTests.swift                       # placeholder
├── Domain/
│   └── MoneyTests.swift                      # value-type semantics + currency precondition
└── Security/
    ├── CertificatePinningValidatorTests.swift
    ├── KeychainServiceTests.swift
    ├── CryptoServiceTests.swift
    └── StubKeychain.swift                    # in-memory test double

FinVaultUITests/
├── FinVaultUITests.swift                     # thin
└── FinVaultUITestsLaunchTests.swift
```

## Layer rules (enforced by code review, not by build settings yet)

```
Presentation (Features/, App/, DesignSystem/, Shared SwiftUI bits)
        │ imports
        ▼
Domain (Domain/Entities, Domain/Repositories, Domain/UseCases, Domain/Errors)
        ▲
        │ imports & implements
Data (Data/Repositories, Data/Security, Data/Networking, Data/Persistence, Data/Fixtures)
```

- Presentation imports **only** Domain. Never `import Data`-anything.
- Data implements Domain protocols. Data never imports Presentation.
- Shared utilities (Logger, Money, Haptics) are intentionally below all layers — pure value types and platform wrappers.
- Cross-tab communication goes through `RootTabCoordinator` (parent), never coordinator-to-coordinator.

## Why this layout

- **One feature = one folder.** Easy to grep, easy to delete, easy to graduate to its own SPM package later (P1 in `ROADMAP.md`).
- **Domain is portable.** The whole `Domain/` tree could be lifted into a `FinVaultDomain` SPM package and used in a watchOS or App Clip target with zero changes.
- **Mock-first wiring.** Every Domain protocol has a `Mock*` impl in `Data/Repositories/` registered in `AppContainer`. Adding a real network impl is additive.
- **Security in `Data/Security/`, not scattered.** Every keychain / biometric / attest / crypto call is in this folder, behind a protocol, easy to audit.

## TODO (production gaps from this doc)

- Modularize into SPM: `FinVaultDomain`, `FinVaultDesignSystem`, `FinVaultSecurity`, `FinVaultNetworking` (P1).
- Add layer-rule lint (e.g. SwiftLint custom rule or a `Package.swift` per module to make import violations build errors) (P1).
- `Resources/` is currently sparse — localization (`Localizable.strings`) lives nowhere yet (P1).

## See also

- [`01-Architecture/01-clean-architecture.md`](../01-Architecture/01-clean-architecture.md) — layer rule deep-dive.
- [`Requirement/01-architecture-delta.md`](../../../Requirement/01-architecture-delta.md) — original folder layout spec.
