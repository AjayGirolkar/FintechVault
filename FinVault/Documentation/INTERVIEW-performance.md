---
title: "Interview Deep Dive — Performance & Instruments"
companion: INTERVIEW-PREP-iOS-Architecture.md
roadmap-session: 7
status: complete
last-updated: 2026-06-09
---

# Performance & Instruments — Architect Vocabulary

Goal: the perf language a senior/lead is expected to speak fluently. Every item is **symptom → tool → fix**, grounded in real FinVault views where possible (`WealthRootView`, `HoldingDetailView`, `SIPsListView`).

## 0. The budget (memorize these numbers)

| Thing | Budget | Why |
|---|---|---|
| Frame (60 Hz) | **16.6 ms** | Miss it → dropped frame (hitch) |
| Frame (120 Hz ProMotion) | **8.3 ms** | Newer iPhones; half the budget |
| Cold launch (Apple target) | **< 400 ms** to first frame | Watchdog kills at ~20 s; users feel > 1 s |
| Main-thread work per frame | small + non-blocking | Any sync I/O / JSON decode on main = hitch |

**Hitch vs frame drop:** a *hitch* is a frame that renders late (commit deadline missed). Apple's term, measured in **ms of hitch time / s**. Two kinds: **commit hitch** (CPU work on main too long) and **render hitch** (GPU/render-server too slow). The Hitches template separates them.

---

## 1. Instruments workflow (the 4 you must name)

Launch: `⌘I` (Product → Profile) → builds **Release** config → pick template. Always profile **Release** on a **real device**, never Simulator (different CPU, no thermal/energy realism, JIT-free).

### Time Profiler — "where is main-thread time going?"
- **Symptom:** UI janky on scroll, spinner stuck, beachball-feel.
- **Tool:** Time Profiler. Samples every 1 ms across all threads. Use **Call Tree** options: *Separate by Thread*, *Invert Call Tree* (hottest leaf first), *Hide System Libraries* (your code only). Filter to the **Main Thread** row.
- **Fix:** find the fat self-time frame → move work off main (`Task.detached` / background actor), cache the result, or do it once instead of per-frame. Heavy `body` recompute shows up here as your view's `body.getter`.

### Allocations — "what is growing and never shrinking?"
- **Symptom:** memory climbs as you navigate, app gets killed (Jetsam) after a while.
- **Tool:** Allocations. **Mark Generation** (generation A) → do an action → return to start state → Mark Generation (B). Anything *persisting* in gen B that should be gone = **abandoned memory**. *Statistics* shows live count + total bytes per class.
- **Fix:** break the retain that keeps it alive (often a closure/`Task`/`Combine` sink capturing `self`), or evict from your cache. **Abandoned ≠ leak** — see §8.

### Leaks — "what is unreachable but not freed?"
- **Symptom:** memory grows; Leaks shows red spikes.
- **Tool:** Leaks (run alongside Allocations). Flags blocks with **no remaining references** (classic retain cycle). Right-click a leak → **Cycles & Roots** to see the cycle graph.
- **Fix:** add `[weak self]` / `unowned` to break the cycle; convert a strong delegate to `weak`. (See INTERVIEW-concurrency-deep.md ARC section.)

### SwiftUI / Hitches (Animation Hitches template) — "which frames render late?"
- **Symptom:** scroll/animation stutters but Time Profiler main thread looks "fine".
- **Tool:** **Animation Hitches** + **SwiftUI** template. SwiftUI track shows **view body counts**, **"Update Groups"**, and *why* a view re-evaluated. Hitches track shows hitch time/s split commit vs render.
- **Fix:** cut unnecessary `body` evaluations (§4), or offload render cost (fewer overlapping blurs/shadows/`drawingGroup`).

**Honorable mentions to name:** **os_signpost / Points of Interest** (instrument your own spans — `OSSignposter`), **Energy Log**, **Network**, **Core Animation FPS**, **Thermal State** (`ProcessInfo.thermalState`).

---

## 2. os_signpost — instrument your own code

```swift
import os
let signposter = OSSignposter(subsystem: "com.finvault.wealth", category: .pointsOfInterest)

func loadNetWorth() async {
    let state = signposter.beginInterval("loadNetWorth")
    defer { signposter.endInterval("loadNetWorth", state) }
    await repository.fetchHistory()   // shows as a named span in Instruments
}
```
- **Why:** Time Profiler tells you *what* is hot; signposts tell you *how long your logical operations take* (e.g. "Wealth onAppear → first chart paint"). Near-zero overhead in Release; the timeline lines up with the Hitches track.
- **Gotcha:** use `.pointsOfInterest` category to surface in the **Points of Interest** instrument; pick stable static names so intervals pair up.

---

## 3. Launch-time optimization

Phases: **pre-main** (dyld loads/links dylibs, rebases, binds, runs `+load`/static initializers) → **main → first frame** (your `App` init, first `body`, first data fetch).

- **Symptom:** slow cold start, blank screen before UI.
- **Tool:** **App Launch** template (timeline of pre-main vs post-main); Xcode Organizer → **Launch Time** metric (real-user MetricKit data); env var `DYLD_PRINT_STATISTICS=1` prints pre-main breakdown.
- **Fixes (by phase):**
  - **Pre-main:** fewer dynamic frameworks (each costs link time) → prefer static linking / merge. Avoid `+load`, heavy global `static let` singletons, and work in type initializers.
  - **Main → first frame:** don't block `init` of `App`/root VM with sync work. Render a skeleton, then fill via `.task`. FinVault already does this: every view uses `.task { await viewModel.onAppear() }` — UI paints first, data streams in.
  - **Defer non-critical:** analytics, pinning warm-up, prefetch — kick off *after* first frame, not in `application(didFinishLaunching)`.
  - **No sync disk/Keychain/JSON on the launch path** — that's a watchdog risk.
- **Number:** target first frame **< 400 ms**; ~**20 s** hard launch limit before the watchdog (`0x8badf00d`) kills you.

---

## 4. SwiftUI hitches — diffing & `@Observable` wins

SwiftUI re-evaluates `body` when a **read** dependency changes. The cost is *how often body runs* × *how heavy body is*.

### `@Observable` (iOS 17+) > `ObservableObject`
- **Symptom:** typing in one field re-renders the whole screen.
- **Why:** `ObservableObject`'s `@Published` fires `objectWillChange` → **every** view observing that object re-renders, even if it read an unrelated property.
- **Fix:** `@Observable` (Observation framework) does **per-property dependency tracking** — a view that only reads `model.netWorth` does *not* re-render when `model.searchText` changes. FinVault uses this: `@Observable WealthCoordinator`, `@Observable` view models. This is the single biggest free SwiftUI win on iOS 17+.

### Stable identity in lists
- **Symptom:** scrolling `SIPsListView` / `WealthRootView` grid hitches, rows re-init, animations glitch.
- **Tool:** SwiftUI instrument shows excessive body counts on rows.
- **Fix:** `ForEach` over `Identifiable` with a **stable** `id` (DB id, not array index, not `UUID()` created in `body` — that mints a new identity every render). FinVault uses `ForEach(sips)` / `ForEach(holdings)` on `Identifiable` models — correct.

### Don't recompute in `body`
- **Symptom:** `HoldingDetailView.priceChart` filters the series (`Chart(filtered, …)`) on every body pass; period switches feel heavy.
- **Fix:** compute `filtered` **in the view model** (or a memoized `let`), not inline in `body`. Body should read precomputed state, not do `O(n)` work. Same for sorting `ClassHoldingsView` holdings — sort in the VM on data/sort-order change, expose the sorted array.

### Shrink invalidation scope
- Split big views into small subviews so a change invalidates only the leaf. Pass **values**, not the whole model, into subviews.
- Use `equatable()` / `EquatableView` or `.id()` deliberately when you can prove a subtree is stable.
- `let` constants and pure helpers don't trigger anything — only observed reads do.

### Animation/visual cost
- **Symptom:** `finScrollReveal` + many shadows/blurs drop frames mid-scroll (render hitch, not commit).
- **Fix:** flatten layered effects; rasterize a static, expensive subtree with `.drawingGroup()` (Metal-backs it) — but only when measured, it can hurt simple views. Respect `reduceMotion` (FinVault already gates reveal on it).

---

## 5. Image decode & downsampling

- **Symptom:** scrolling a list of holding/logo images hitches; memory balloons.
- **Why:** a JPEG/PNG is small on disk but **decodes to W×H×4 bytes** in RAM, and decode happens on the **main thread** at draw time if you hand `UIImage(named:)` straight to an `Image`. A 4000×3000 photo = ~48 MB decoded — for a 80 pt thumbnail.
- **Tool:** Time Profiler shows `ImageIO`/decode on main; Allocations shows huge `ImageIO`/`CG` backing stores.
- **Fix:** **downsample** with ImageIO to the *display* pixel size on a background queue, cache the small result:

```swift
func downsample(_ url: URL, to pointSize: CGSize, scale: CGFloat) -> UIImage? {
    let src = CGImageSourceCreateWithURL(url as CFURL,
        [kCGImageSourceShouldCache: false] as CFDictionary)!
    let maxPixel = max(pointSize.width, pointSize.height) * scale
    let opts: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceShouldCacheImmediately: true,        // decode now, off main
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: maxPixel ]
    guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
    else { return nil }
    return UIImage(cgImage: cg)
}
```
- **Gotchas:** `AsyncImage` does **not** downsample (decodes full size) and doesn't cache across scrolls — fine for one-offs, bad for lists. For lists, decode+downsample yourself (or a cache layer). Size the thumbnail to **points × screen scale**, not source size.

---

## 6. List virtualization

- **Symptom:** building a screen with 1000 rows is slow / memory-heavy; `VStack` inside `ScrollView` freezes.
- **Why:** `VStack`/`HStack` and a plain `ForEach` in a `ScrollView` **materialize every child eagerly**. `List` and `LazyVStack`/`LazyVGrid` build cells **lazily** (only what's near the viewport) and reuse.
- **Tool:** Allocations (all rows alive at once) + SwiftUI instrument (every row's body ran on appear).
- **Fix:** use `List`, or `LazyVStack`/`LazyVGrid` in a `ScrollView`. FinVault's `WealthRootView` correctly uses `LazyVGrid` for the asset-class grid. Keep row content cheap; avoid per-row heavy work in `.onAppear`.
- **Gotchas:** `Lazy*` only virtualizes — it doesn't recycle view *instances* like UIKit's `dequeueReusableCell`, so a heavy row body still costs on first appearance. Paginate large data (see INTERVIEW-networking-deep.md keyset pagination) instead of loading 10k rows. Don't wrap a `List` in extra `ScrollView`s.

---

## 7. Main-thread hygiene (the cause behind most hitches)

Rule: **main thread only touches UI.** Everything else (network, JSON decode, disk, Keychain, crypto, image decode, sorting big arrays) runs off-main.

- **Symptom:** spinner freezes, scroll stutters during a load.
- **Tool:** Time Profiler (Main Thread row shows the offending call); **Main Thread Checker** (runtime, flags UIKit/AppKit off-main); Thread Sanitizer for data races.
- **Fixes / patterns:**
  - Modern Swift Concurrency does the hop for you: `await repo.fetch()` suspends, work runs off the actor, result resumes. Mark the VM `@MainActor` so state writes land on main automatically.
  - Don't `DispatchQueue.main.sync` (deadlock risk) and don't `Task { @MainActor in heavyWork() }` (that puts heavy work back on main). Compute on a background actor / `Task.detached`, then assign to `@MainActor` state.
  - Decode JSON in the networking layer off-main, return value types (`Sendable`), update UI on main.
  - Beware "accidentally main": a `@MainActor` repository will pull its work onto main — keep data work off the main actor.

```swift
@MainActor @Observable final class WealthViewModel {
    private(set) var state: WealthState = .loading
    func onAppear() async {
        let snapshot = await repository.loadSnapshot()  // off-main work
        state = .loaded(snapshot)                        // back on main, automatic
    }
}
```

---

## 8. Memory: leak vs abandoned vs cache

Three different bugs, often confused — name the distinction:

| Term | Meaning | Tool signal | Fix |
|---|---|---|---|
| **Leak** | Allocated, now **unreachable**, never freed (retain cycle) | Leaks instrument red | Break cycle: `[weak self]` / `weak` delegate |
| **Abandoned** | Still **reachable** but should be gone (you forgot to evict) | Allocations gen B persists | Drop the reference / evict cache |
| **Cache (intended)** | Held on purpose, bounded | Steady, capped | Add eviction (count/cost limit, TTL) |

- **Retain-cycle sources to name:** closure capturing `self` stored on `self`; `Timer`/`CADisplayLink` targeting `self`; long-lived `Task {}` capturing `self`; parent↔child both strong; `Combine` sink without `[weak self]`.
- **`weak` vs `unowned`:** `weak` → optional, auto-nils, use when the other side may outlive self. `unowned` → non-optional, **crashes if accessed after dealloc**, use only when lifetimes are guaranteed (e.g. child never outlives parent). When unsure, `weak`.
- **Verify a fix:** add a `deinit { print(...) }`, navigate away, confirm it fires. Or Memory Graph Debugger (Xcode → Debug Memory Graph) → purple `!` badges = leaks, inspect the retaining chain.

---

## 9. Rapid-fire interview answers (one-liners)

- **"App scrolls badly — debug it?"** Profile Release on device → Time Profiler main thread for commit hitches; if main looks clean, Animation Hitches/SwiftUI for render hitches & body counts → fix the hot path (off-main work, fewer body evals, downsample images).
- **"Memory keeps growing?"** Allocations + generations to find abandoned memory; Leaks for cycles; Memory Graph to see the retaining chain. Distinguish leak vs abandoned vs intended cache.
- **"Why is `@Observable` faster than `ObservableObject`?"** Per-property dependency tracking vs object-wide `objectWillChange` → fewer body re-evaluations.
- **"Cold launch slow?"** Split pre-main (dylibs, static init) vs post-main (your init/first frame). Fewer dynamic frameworks, no sync work on launch path, paint skeleton then `.task`-load. Target < 400 ms.
- **"`List` vs `LazyVStack`?"** Both lazy-build. `List` gives free separators/swipe/selection + section recycling; `LazyVStack` is leaner/more customizable. Plain `VStack` in `ScrollView` builds everything eagerly — avoid for long content.
- **"Image list hitches?"** Full-size decode on main. Downsample with ImageIO to display size on a background queue and cache. `AsyncImage` doesn't downsample.
- **"60 vs 120 Hz budget?"** 16.6 ms vs 8.3 ms per frame.
- **"Where do you measure real-user perf?"** MetricKit + Xcode Organizer (launch time, hitch rate, hang rate, memory) — field data, not just local Instruments.

---

## FinVault hooks recap (cite these in the room)
- `WealthRootView` — Swift Charts (net-worth line, asset donut) + `LazyVGrid` → virtualization + chart-recompute story.
- `HoldingDetailView.priceChart` — inline `Chart(filtered,…)` → "move the filter into the VM" example.
- `ClassHoldingsView` — sortable holdings → "sort in VM, not body".
- `SIPsListView` — `finScrollReveal` gated on `reduceMotion` → render-hitch + accessibility story.
- `@Observable WealthCoordinator` / view models, `.task { await onAppear() }` everywhere → per-property tracking + paint-then-load launch story.
