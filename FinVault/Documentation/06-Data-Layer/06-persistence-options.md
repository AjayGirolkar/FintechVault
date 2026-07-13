---
status: stable
last-updated: 2026-06-22
covers: feat/smart-insights-offline
---

# Persistence Options on iOS — Decision Guide

> What: when to reach for which storage. Why: "which database would you pick and why?" is a standard architect question; FinVault ships SwiftData + an in-memory cache and this is the comparison behind that choice. Where: [SwiftDataTransactionsStore.swift](../../FinVault/Data/Persistence/SwiftDataTransactionsStore.swift), [Data/Cache/](../../FinVault/Data/Cache/).

## The options

| Option | Model | Query | Encrypted | Best for | Avoid for |
|---|---|---|---|---|---|
| `UserDefaults` | key→plist | none | no | tiny prefs, flags | anything PII / large / relational |
| Keychain | key→blob | none | yes (HW) | tokens, keys, small secrets | bulk data, queries |
| File (Codable→JSON) | your structs | manual | via file protection | small snapshots, caches, fixtures | querying, large mutation |
| SQLite (raw / GRDB) | tables | full SQL | via SQLCipher | max control, heavy queries, migrations | rapid prototyping |
| Core Data | object graph | `NSPredicate` / `NSFetchedResultsController` | store-level | mature apps, complex graphs, UIKit | greenfield SwiftUI-only (verbose) |
| **SwiftData** | `@Model` classes | `#Predicate` / `@Query` | via file protection | iOS 17+ SwiftUI apps, offline durability | iOS <17, gnarly legacy migrations |
| Realm (3rd-party) | live objects | live results | yes | reactive live queries | adds a dependency (FinVault avoids) |

## SwiftData vs Core Data

SwiftData is a Swift-native layer (often) over the same Core Data engine. Differences:
- `@Model` macro instead of a `.xcdatamodeld` editor.
- `ModelContainer` / `ModelContext` instead of `NSPersistentContainer` / `NSManagedObjectContext`.
- `#Predicate` is type-safe and compile-checked vs stringly `NSPredicate`.
- `@Query` auto-updates SwiftUI views — no `NSFetchedResultsController`.

Trade-off: SwiftData is iOS 17+, younger, and has fewer escape hatches for complex migrations and concurrency. Core Data stays the answer for heavy legacy graphs and fine-grained control.

## Why FinVault picked SwiftData (+ value-type boundary)

Offline-durable transactions on an iOS 17+ SwiftUI app — SwiftData is the lowest-ceremony fit and keeps the no-3rd-party-deps rule (vs Realm). The catch: `ModelContext` and `@Model` objects are **not `Sendable`**. FinVault confines them to an `actor` ([SwiftDataTransactionsStore](../../FinVault/Data/Persistence/SwiftDataTransactionsStore.swift)) that only ever returns the `Sendable` value-type `Transaction`, mapping to/from `TransactionEntity` inside the actor — the same boundary discipline used by the [background download manager](../08-Networking/04-background-downloads.md).

`autosaveEnabled = false` gives transactional control: batch a sync, `save()` once, know exactly when writes hit disk (deterministic tests + faster bulk import).

## Layering: cache vs durable store

Decorator pattern. `Cached*Repository` ([Data/Cache/](../../FinVault/Data/Cache/)) wraps the live repository and serves reads from a short-TTL in-memory cache; `OfflineTransactionsRepository` + the SwiftData store give durable offline reads. The domain only ever sees a repository protocol, so caching and persistence are swappable decorators.

## Migrations

- Additive / rename → lightweight migration (SwiftData infers).
- Breaking → `SchemaMigrationPlan` with `VersionedSchema` stages + a custom `migrate` closure.
- Always: version the schema, test migration on a seeded old store in CI, never mutate a shipped `@Model` in place.

## See also
- Q&A: [INTERVIEW-QA-GUIDE.md §3](../INTERVIEW-QA-GUIDE.md#3-databases--persistence)
- Offline store deep dive: [INTERVIEW-offline-store.md](../INTERVIEW-offline-store.md), [05-offline-store.md](./05-offline-store.md)

## Change log
- 2026-06-22 — Created. Persistence comparison table + SwiftData-vs-Core-Data + migration notes.
