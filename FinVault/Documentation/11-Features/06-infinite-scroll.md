---
status: stable
last-updated: 2026-06-22
covers: feat/smart-insights-offline
---

# Infinite Scroll, Prefetch & Background Refresh

> What: a reusable cursor-driven infinite-scroll list. Why: render a 50k-row feed with bounded memory and no mid-scroll spinners. Where: [`PaginatedList.swift`](../../FinVault/Features/Common/PaginatedList.swift). Data-side keyset pagination: [INTERVIEW-networking-deep.md §3](../INTERVIEW-networking-deep.md).

## How it works

`List` / `LazyVStack` are virtualized — only on-screen rows (+ a small buffer) are realized, so row count doesn't drive memory. `PaginationModel` is `@MainActor @Observable`, so every mutation is serialized on the main actor (no locks, no double-fire). Each row's `onAppear` calls `itemAppeared`, which loads the next page only when the user is within `prefetchDistance` of the end — new rows arrive **before** they're scrolled to, so there's no spinner mid-scroll.

```swift
@State private var model = PaginationModel<Transaction, TxCursor> { cursor, limit in
    let page = try await repo.transactions(after: cursor, limit: limit)   // keyset query
    return (items: page.rows, next: page.nextCursor)
}

var body: some View {
    PaginatedList(model: model) { tx in TransactionRow(tx) }
}
```

The expensive `loader` runs off the main actor (it's `async`); only the append touches `@MainActor`. The footer renders load / retry / "all caught up" from `model.phase` + `model.hasMore`.

## Why `onAppear`-on-last-row, not scroll-offset

Reading `GeometryReader` scroll offset to detect "near bottom" is fragile (coordinate-space math, fires every frame). An `onAppear` on the N-from-last row is declarative, virtualization-aware, and fires exactly once per row.

## Image rows

Don't put plain `AsyncImage` in a long list — it decodes full-size and doesn't cache across scrolls. Downsample to `point × UIScreen.scale` and cache decoded thumbnails (`NSCache`); cancel the decode on `onDisappear`. See [INTERVIEW-performance.md §5–6](../INTERVIEW-performance.md).

## Background refresh

- Foreground: pull-to-refresh resets the cursor and reloads page 1.
- Backgrounded: `BGAppRefreshTask` (`BGTaskScheduler`) warms page 1 opportunistically — OS-budgeted, not guaranteed timing. See [INTERVIEW-lifecycle-background.md](../INTERVIEW-lifecycle-background.md).

## TODO (production gaps)
- Add a keyset method to `PaymentsRepositorying` / `TransactionsRepositorying` (`transactions(after:limit:)`) so the live + cached + offline conformers return a real `next` cursor; today `transactions(for:limit:)` is limit-only. Then wire `PaginatedList` into TransactionsTab "See all history".
- Pull-to-refresh + `BGAppRefreshTask` registration.
- `URLProtocol`-stubbed tests for the pagination state machine (first page, prefetch trigger, end-of-list, failure→retry).

## Change log
- 2026-06-22 — Created. Reusable `PaginationModel` + `PaginatedList` (prefetch, phase footer); pattern documented.
