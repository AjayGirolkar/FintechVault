---
status: living
last-updated: 2026-05-01
covers: 90c68dc
---

# API client and endpoints

> **TL;DR** — `APIClient` is now the shared transport actor for both demo-fixture networking and real HTTP calls. `Endpoint` enums describe request shape once (`path`, `method`, `queryItems`, `body`, `mockJSONFile`), and the client either loads bundled JSON through `JSONMockLoader` or performs a live `URLSession` request with retry and certificate-pinning delegate wiring. This is the first real consumer of the Session 5 networking scaffolding, but it still has production gaps: no auth header injection, no DTO layer, `requestVoid` assumes a JSON body instead of handling `204 No Content`, and `AppContainer` does not pass real pin hashes into the client.

## Concept

The new networking stack introduces a single transport boundary:

```
AppContainer
  └─ APIClient(mode: .mock | .live)
       ├─ request(endpoint)     -> Decodable response
       ├─ requestVoid(endpoint) -> mutation / side-effect
       └─ Endpoint enum         -> path + verb + query + body + fixture file
```

The important design choice is that repositories no longer know whether data came from bundled JSON or the network. They ask `APIClient` for a typed value, and `APIClient` decides how to fulfill it.

## Why it matters

- **One switch flips the app between demo and backend-backed data.** `AppContainer.useLiveAPI` selects `.mock` or `.live`.
- **Mock and live share the same endpoint definitions.** The same `AccountsEndpoint.list` drives `accounts.json` in demo mode and `GET /api/v1/accounts` in live mode.
- **Retry, pinning, and JSON configuration move out of repositories.** `Live*Repository` types stay thin and protocol-focused.
- **Fixture-backed UI remains fast.** Mock mode preserves deterministic development and screenshot workflows.

## In FinVault

### Bootstrapping from `AppContainer`

`AppContainer` now has two live-data toggles:

- Launch argument: `-liveAPI`
- Environment variable: `FINVAULT_USE_LIVE_API=1`

If either is present, `apiClient` is built in live mode using `FINVAULT_API_BASE_URL` or the default `https://api.finvault.app`. Otherwise it stays in mock mode.

That means the repository layer no longer needs a dedicated "mock loader" branch per implementation. The mode choice happens once, at the transport boundary.

### `APIClient` as an actor

`APIClient` is declared as an `actor`, which is a good fit for three reasons:

1. It owns mutable transport configuration (`URLSession`, encoder/decoder, retry policy).
2. Future auth refresh or request-serialization logic can stay isolated in one concurrency domain.
3. Repositories can share one client instance without thread-safety work.

The client keeps:

- `mode: .mock | .live(baseURL:)`
- `session: URLSession`
- `retryPolicy: RetryPolicy`
- `JSONDecoder` / `JSONEncoder` configured for ISO-8601 dates

### `Endpoint` as the request DSL

Every request shape conforms to:

```swift
protocol Endpoint: Sendable {
    var path: String { get }
    var method: HTTPMethod { get }
    var queryItems: [URLQueryItem] { get }
    var body: Data? { get }
    var mockJSONFile: String { get }
}
```

This is intentionally small. Endpoint enums own URL construction inputs and mock-fixture lookup names, while `APIClient` owns actual transport behavior.

The current endpoint families are:

| Endpoint enum | Area covered |
|---|---|
| `AccountsEndpoint` | account list, balance history, net-worth history, transfer |
| `TransactionsEndpoint` | account transactions, append transaction |
| `CardsEndpoint` | cards, PAN reveal, statements, mandates |
| `PaymentsEndpoint` | saved bills, billers, bill fetch, offers |
| `ProfileEndpoint` | profile, payment prefs, support tickets, addresses, beneficiaries |
| `PortfolioEndpoint` | snapshot, holdings, SIPs, goals |
| `NotificationsEndpoint` | feed, unread count, mark read |

### Mock mode

In `.mock` mode, the request path is:

1. Sleep for 300 ms to simulate latency.
2. Read `Bundle.main` JSON via `JSONMockLoader`.
3. Decode using the same ISO-8601 `JSONDecoder` used in live mode.

This matters because the app now exercises real decoding even when no server is involved. A broken fixture shape will fail in the same place a broken backend payload would fail.

`mockJSONFile` is also expressive enough for per-entity fixture lookup:

- `AccountsEndpoint.balanceHistory` maps to `balance_history_<uuidPrefix>`
- `TransactionsEndpoint.list` maps to `transactions_<uuidPrefix>`
- `CardsEndpoint.cardTransactions` maps to `card_transactions_<uuidSuffix>`

That convention keeps the endpoint code readable while still letting fixtures vary by resource identity.

### Live mode

In `.live` mode, `APIClient` currently:

1. Builds a `CertificatePinningValidator` from `pinnedHashes`.
2. Wraps it in `PinnedURLSessionDelegate`.
3. Creates a dedicated `URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)`.
4. Constructs `URLComponents` from `baseURL + endpoint.path + queryItems`.
5. Sets `Content-Type` and `Accept` to `application/json`.
6. Runs the request through retry logic.

Retry behavior today is:

- Retry network failures and server-side failures that surfaced as `APIError.httpError` with `statusCode >= 500`
- Do **not** retry 4xx responses
- Do **not** retry decode failures

That is a sensible first cut and matches the intent of the existing `RetryPolicy` doc.

### Response decoding strategy

`APIClient.request<T>` decodes directly into the generic `T: Decodable & Sendable` requested by the repository. That makes repository code very small:

```swift
func fetchAccounts() async throws -> [Account] {
    try await apiClient.request(AccountsEndpoint.list)
}
```

The tradeoff is that Domain entities have become part of the wire contract. There is no DTO or mapper layer in between.

### `requestVoid` for mutations

Mutations such as transfers, mark-read, delete goal, or update profile use `requestVoid(_:)`. In live mode it currently calls `liveRequest` and decodes an internal `EmptyResponse`.

That means the server is expected to return a JSON body that successfully decodes as `{}`. If the backend returns a perfectly valid `204 No Content`, the current code path will fail during decoding. This is now one of the highest-signal production gaps in the new stack.

## Best practices observed

- **Single shared request path** for mock and live modes reduces drift.
- **Actor isolation** keeps transport state centralized and future-proof.
- **Endpoint enums group requests by domain area** instead of scattering URLs across repositories.
- **Shared ISO-8601 encoding/decoding** avoids mismatched date behavior between mock and live.
- **Retry behavior is centralized** instead of duplicated in each repository.

## Pitfalls

- **Pinning configuration is split in two places.** `AppContainer` still owns `certificatePinningValidator`, but `APIClient` builds a separate validator internally and `AppContainer` does not pass real hashes into it.
- **No auth header injection exists yet.** Live requests do not attach access tokens or request identity.
- **Domain entities are decoded directly from the wire.** There is no DTO boundary protecting `Domain/` from backend schema churn.
- **`requestVoid` assumes JSON success bodies.** `204 No Content` is not handled.
- **Endpoint body encoding is lossy.** Most endpoint enums use `try? JSONEncoder().encode(...)`, which silently becomes `nil` if encoding ever fails.
- **`APIError` stops at transport concerns.** It is not yet mapped into `VaultError` or user-facing error taxonomy.

## TODO

- ROADMAP P1 #60 — harden `APIClient` into the production-grade network client (auth headers, error mapping, app-level pin wiring).
- ROADMAP P0 #80 — make `requestVoid` accept empty successful responses such as `204 No Content`.
- ROADMAP P1 #81 — introduce DTOs / mappers so live JSON does not decode directly into Domain entities.

## Change log

- 2026-05-01 — Added documentation for `APIClient`, `Endpoint`, `JSONMockLoader`, and the new live/mock request flow.

## See also

- [01-pinned-url-session.md](./01-pinned-url-session.md) — Session 5 transport scaffolding and pinning intent.
- [02-retry-policy.md](./02-retry-policy.md) — retry/backoff behavior now consumed by `APIClient`.
- [../06-Data-Layer/04-live-repositories.md](../06-Data-Layer/04-live-repositories.md) — repository layer built on top of this client.
- [../01-Architecture/03-dependency-injection.md](../01-Architecture/03-dependency-injection.md) — `AppContainer` construction patterns.
