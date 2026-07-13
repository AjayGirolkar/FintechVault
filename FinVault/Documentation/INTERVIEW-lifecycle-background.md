---
title: App Lifecycle, Background Tasks & Push — Architect Tier
companion: INTERVIEW-PREP-iOS-Architecture.md
status: active
last-updated: 2026-06-21
---

# Lifecycle, Background Execution & Push

> The OS owns your process — it suspends, wakes, and kills you on its schedule. An architect designs around that. FinVault hints at this: a `device_tokens` table (push), `statements`/`audit` that want background sync (ROADMAP #24 BGTaskScheduler), and a biometric-unlock gate that's a lifecycle concern.

## 1. The lifecycle states + scene model

```mermaid
stateDiagram-v2
    [*] --> NotRunning
    NotRunning --> Inactive: launch
    Inactive --> Active: become active
    Active --> Inactive: interrupt (call, notif)
    Inactive --> Background: home/lock
    Background --> Suspended: nothing to run
    Suspended --> NotRunning: OS reclaims memory
    Background --> Inactive: foreground
```

- **SwiftUI:** `@Environment(\.scenePhase)` → `.active / .inactive / .background`. FinVault uses this to **re-lock + blur on `.inactive`** (privacy: hide balances in the app switcher) and require biometric unlock on return to `.active`.
- **Suspended ≠ killed** — suspended keeps memory, resumes fast. NotRunning loses everything → state restoration matters.
- **`applicationWillResignActive`** = the moment to **redact the screen** (snapshot the OS takes for the app switcher would otherwise leak the balance).

```swift
.onChange(of: scenePhase) { _, phase in
    switch phase {
    case .inactive, .background: appLock.engagePrivacyShield()   // blur + require re-auth
    case .active:               Task { await appLock.unlockIfNeeded() }
    @unknown default: break
    }
}
```

## 2. Background execution — pick the right tool

| Need | API | Budget |
|------|-----|--------|
| Finish a short task after backgrounding | `beginBackgroundTask` | ~30 s, best-effort |
| Periodic app refresh (sync statements/flags) | `BGAppRefreshTask` | minutes, OS-scheduled by usage |
| Long maintenance (re-encrypt, reconcile) | `BGProcessingTask` | longer, on charger/idle |
| Large up/download surviving suspension | **background `URLSession`** | OS-run, wakes app on completion |
| Server-initiated wake | **silent push** (`content-available`) | throttled, not guaranteed |

```swift
// Register once (ROADMAP #24 — background sync of statements + audit upload)
BGTaskScheduler.shared.register(forTaskWithIdentifier: "com.finvault.sync", using: nil) { task in
    let op = Task {
        try await syncUseCase.run()
        task.setTaskCompleted(success: true)
    }
    task.expirationHandler = { op.cancel() }    // OS reclaiming — cancel cooperatively
}
// Reschedule on each background entry; never assume it ran.
```

- **`expirationHandler` is mandatory** — the OS yanks the budget; you must cancel + checkpoint or you're killed mid-write (corruption risk for an audit log).
- **BGTask scheduling is a *request*, not a guarantee** — the OS decides based on battery, usage, Low Power Mode. Design for "might not run for a day"; never put correctness on it (money correctness is server-mediated, not background-dependent).

## 3. Background URLSession — the resumable-transfer pattern

```swift
let cfg = URLSessionConfiguration.background(withIdentifier: "com.finvault.statements")
cfg.isDiscretionary = true; cfg.sessionSendsLaunchEvents = true
// OS runs the transfer in its own process; relaunches app -> handleEventsForBackgroundURLSession
```

- Survives app suspension/termination; the OS **relaunches** the app into the background on completion → you must persist the completion handler and call it.
- Right tool for **statement upload/download** that must finish even if the user leaves. Pairs with the resumable-upload system-design rep (`INTERVIEW-systemdesign-reps.md`).

## 4. Push notifications — the architecture (device_tokens table)

```mermaid
flowchart LR
    APP[app] -->|register| APNS[APNs]
    APNS -->|device token| APP
    APP -->|POST token + JWT| EF[Edge Fn] --> DB[(device_tokens)]
    SERVER[backend event] --> EF2[send] -->|token| APNS
    APNS -->|deliver| APP
```

- **APNs token ≠ identity** — it rotates; store per-user in `device_tokens` (RLS owner-scoped), refresh on every launch, prune stale on APNs feedback.
- **Token auth (`.p8`) over cert** — one key, no yearly cert rotation; key lives **server-side**, never in the app.
- **Notification types:** *alert* (user-visible), *silent* (`content-available: 1`, wakes app to sync — throttled, unreliable), *critical* (entitlement-gated). For a transfer-received alert: alert push + a silent push to refresh the ledger.
- **Payload carries no money data** — push is not a trusted/secure channel; send "you received a transfer", app fetches the real amount over the authenticated API. *Same rule as analytics: no PII/amounts on an untrusted channel.*
- **Rich/actionable** — Notification Service Extension to decrypt/modify; Notification Content Extension for custom UI. Mention `UNUserNotificationCenter` for handling + deep-link routing on tap (into the Coordinator path).

## 5. State restoration & deep links

- **`@SceneStorage`** persists per-scene UI state (selected tab, nav path) across cold launch — ROADMAP #25/#26 (FinVault doesn't yet; call it out as the gap).
- **Re-auth on restore** — restoring into a money screen must still pass biometric unlock; restoration restores *navigation*, not *trust*.
- **Deep link / universal link** → route through `AppCoordinator.path` (ROADMAP #16 `finvault://`), not ad-hoc — keeps navigation type-safe and testable.

## Rapid-fire Q&A

- **Q: How do you stop balances leaking in the app switcher?** Privacy shield (blur/overlay) on `.inactive` via `scenePhase`, before the OS snapshots; require biometric re-auth on `.active`.
- **Q: BGAppRefreshTask vs BGProcessingTask?** Refresh = short, frequent, app-update (sync flags/statements). Processing = long, on-charger/idle (re-encrypt, reconcile). Both OS-scheduled, never guaranteed.
- **Q: Upload must finish after the user leaves — how?** Background `URLSession` (`.background` config) — OS runs it in its own process and relaunches the app on completion.
- **Q: Can you rely on a background task running on time?** No — it's a request; OS decides by battery/usage. Correctness (money) is server-mediated; background is best-effort sync only.
- **Q: Where does the APNs device token live, and what's in a push payload?** Per-user in an RLS-scoped `device_tokens` table, refreshed each launch. Payload carries no amounts/PII — push is untrusted; app fetches real data over the authenticated API.
- **Q: expirationHandler — why mandatory?** OS reclaims the budget; you must cancel cooperatively + checkpoint, or get killed mid-write and corrupt state (e.g. a half-written audit row).

**What the interviewer tests:** do you respect that the OS owns the process lifecycle, choose the right background primitive per job, and never trust push/background for correctness or for carrying sensitive data.
