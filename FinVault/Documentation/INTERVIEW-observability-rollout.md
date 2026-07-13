---
title: Production Observability & Rollout — Architect Tier
companion: INTERVIEW-PREP-iOS-Architecture.md
status: active
last-updated: 2026-06-21
---

# Observability & Rollout — crash, metrics, flags, kill-switch

> "How do you know prod is healthy, and how do you turn a flow off without an app update?" FinVault has `OSLog` subsystems (`10-Observability/`) but **no crash reporter** (ROADMAP P0 #3) and **no remote feature-flag / kill-switch** (ROADMAP P0 #4). These two gaps are the difference between *shipping* and *operating* an app — pure architect territory.

## 1. The three pillars

```mermaid
flowchart LR
    subgraph OBS[Observability]
        L[Logs - OSLog] 
        M[Metrics - MetricKit]
        C[Crashes - MetricKit/Sentry]
        T[Traces - OSSignposter]
    end
    subgraph CTRL[Control plane]
        FF[Feature flags]
        KS[Kill switch]
        RC[Remote config]
        MV[Min-version gate]
    end
    OBS -->|signal| DECIDE{is prod healthy?}
    DECIDE -->|no| KS
```

Observability answers *"is it broken?"*; the control plane lets you *act* without a binary ship. An architect needs both halves.

## 2. Logging — structured, privacy-safe (FinVault already does this)

```swift
enum Log { static let payment = Logger(subsystem: "com.finvault", category: "payment") }
Log.payment.error("transfer failed \(code, privacy: .public) acct=\(id, privacy: .private)")
```

- **`OSLog`/`Logger`** — per-layer subsystems (`10-Observability/01-oslog-subsystems.md`), structured, near-zero overhead, viewable in Console/Instruments.
- **`privacy:` annotations are the fintech rule** — status codes `.public`, anything user-identifying `.private` (redacted in logs). *Never log PAN, tokens, amounts in cleartext* (ROADMAP #58, #72).
- **No PII in telemetry** — same split as `VaultError`'s userMessage/technicalReason: log the technical reason, not the user's data.

## 3. Crash + metrics — MetricKit first (no SDK, no key)

```swift
final class MetricsSubscriber: NSObject, MXMetricManagerSubscriber {
    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        for p in payloads { p.crashDiagnostics?.forEach { upload($0.jsonRepresentation()) } }
    }
}
MXMetricManager.shared.add(subscriber)   // launch metrics, hangs, crashes, disk/CPU
```

- **MetricKit** — Apple-native, on-device aggregated diagnostics: crash stacks, **launch time, hang rate, CPU/memory/disk**, scroll hitches. Zero third-party SDK, zero data leaving to a vendor (a privacy win for fintech). Delivered next-launch in `MXDiagnosticPayload`.
- **vs Sentry/Crashlytics** — richer dashboards + real-time + breadcrumbs, but a third-party SDK + data-processing agreement. For a regulated app, **MetricKit-first, add a vendor only if you need real-time triage** — and route it through your own backend if compliance demands data residency.
- **dSYM upload** (from CI, previous doc) is what makes the stacks symbolicated.
- **Wire `OSSignposter` spans** (ROADMAP #75) around `LoadDashboardUseCase`, `SubmitTransferUseCase`, `CryptoService.seal/open` → these show up in MetricKit's signpost metrics and Instruments.

## 4. Feature flags + kill switch (the ROADMAP P0 #4 gap)

The single most important architect tool for shipping safely:

```swift
protocol FeatureFlagProviding: Sendable {
    func isEnabled(_ flag: Flag) async -> Bool
}
// Fetched at launch + refreshed; cached locally so a network blip doesn't dark the app.
enum Flag { case razorpayEnabled, newTransferFlow, killTransfers }
```

- **Ship dark, flip live** — merge code behind `if await flags.isEnabled(.newTransferFlow)`; release the binary with it off; enable for 1% → 100% server-side. Decouples *deploy* from *release*.
- **Kill switch** — a flag like `.killTransfers` that, when flipped, disables a flow app-wide **without an App Store update**. This is the real rollback (App Store phased release can't undo a binary — see CI/CD doc).
- **Where it lives** — Supabase: a `feature_flags` table behind an Edge Function, owner/role-scoped, cached on device with a TTL + a safe default (**fail toward the safe state** — kill-switch defaults *on* if config can't load for a money flow).
- **Min-version gate** — server returns `min_supported_version`; below it, force-upgrade. Your escape hatch for a shipped money bug.

```mermaid
flowchart LR
    APP[app launch] -->|GET /flags + JWT| EF[Edge Fn]
    EF --> DB[(feature_flags)]
    EF -->|flags JSON| APP
    APP --> CACHE[(local cache + TTL<br/>safe defaults)]
```

## 5. Analytics & funnels (without leaking money data)

- **Event taxonomy** — name events as `screen.action` (`transfer.confirm_tapped`), version the schema, **no amounts/PII in properties**.
- **Server-side preferred** — derive funnels from your own audit/event tables (you already have an append-only audit log) rather than a client SDK that phones a vendor. Compliance-friendly + single source of truth.
- **Consent** — analytics gated behind ATT/consent; a fintech defaults conservative.

## 6. The operating loop (say this out loud)

> "Observe with MetricKit + OSLog → detect a launch-time regression or crash spike → **flip the kill switch / roll the flag back to 0%** instantly → fix forward → re-ramp. The binary is slow and one-way; config is the fast, reversible control plane."

## Rapid-fire Q&A

- **Q: No crash reporter today — what do you add, and why that one?** MetricKit first: Apple-native, no SDK, no data to a third party (fintech privacy), gives crashes + launch + hangs. Add Sentry only if real-time triage is needed, routed through our backend.
- **Q: A flow is crashing in prod — you can't ship for hours. Now what?** Kill switch (remote feature flag) disables the flow app-wide instantly; no App Store wait. That's why code ships behind flags.
- **Q: Where do feature flags live for FinVault?** `feature_flags` table behind an Edge Function, JWT-scoped, cached on device with TTL + safe defaults that fail toward the safe state.
- **Q: How do you avoid leaking money data into telemetry?** `OSLog` `privacy: .private` redaction, event schemas with no amounts/PII, server-side funnels off the audit log, no raw third-party SDK for sensitive flows.
- **Q: Deploy vs release — difference?** Deploy = binary in users' hands. Release = feature turned on (via flag). Decoupling them is what makes rollout safe and reversible.
- **Q: dSYM — why care?** Without it, prod crash stacks are unsymbolicated hex. CI uploads dSYMs so MetricKit/vendor stacks are readable.

**What the interviewer tests:** can you *operate* a prod app — detect health, and act (kill-switch/flag) without a binary ship — and do you keep telemetry privacy-safe for a regulated domain.
