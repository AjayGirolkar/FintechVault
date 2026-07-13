---
title: CI/CD & Release Engineering — Architect Tier
companion: INTERVIEW-PREP-iOS-Architecture.md
status: active
last-updated: 2026-06-21
---

# CI/CD & Release Engineering — pipeline, signing, rollout

> An architect owns the path from commit → App Store, including the gates that stop a bad build from reaching real money. FinVault today has **no CI workflow** (ROADMAP P1 #11) and ships secrets via gitignored `Secrets.*.xcconfig`. This doc is the target pipeline + the talking points.

## 1. The pipeline shape

```mermaid
flowchart LR
    PR[PR opened] --> LINT[SwiftLint + format]
    LINT --> BUILD[xcodebuild build]
    BUILD --> TEST[xcodebuild test<br/>unit + UI matrix]
    TEST --> SEC[security gate<br/>secret scan + dep audit]
    SEC --> MERGE{merge to main}
    MERGE --> ARCH[archive + sign]
    ARCH --> TF[TestFlight upload]
    TF --> PHASED[phased App Store release]
```

Two triggers: **PR** runs cheap gates (lint, build, test) fast; **main merge / tag** runs the expensive signed archive + distribution.

## 2. CI on PR (the gate)

```yaml
# .github/workflows/test.yml — ROADMAP P1 #11
name: CI
on: { pull_request: { branches: [main] } }
jobs:
  test:
    runs-on: macos-15
    steps:
      - uses: actions/checkout@v4
      - run: swiftlint --strict          # boundary + style gate, fail on warning
      - run: |
          xcodebuild test \
            -scheme FinVault \
            -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
            -resultBundlePath Result.xcresult \
            CODE_SIGNING_ALLOWED=NO        # no signing needed for sim tests
```

- **`CODE_SIGNING_ALLOWED=NO`** on PR — sim tests don't need certs; keeps PR CI keychain-free and fast.
- **Test matrix** — at minimum the flows ROADMAP #10 names: unlock, transfer happy path, logout. Drive determinism with launch args (`-uiTest`, `-fakeBiometricSuccess`) — already wired in `AppContainer`.
- **`-resultBundlePath`** → parse `.xcresult` for the PR comment (coverage, failures).
- **Strict, not advisory** — a money app fails the PR on lint/test, not warns.

## 3. Code signing — the architect's least-favorite, most-asked topic

| Concept | One-liner |
|---------|-----------|
| **Certificate** | proves *who* (your dev/distribution identity), lives in CI keychain |
| **Provisioning profile** | binds cert + app ID + entitlements + devices |
| **Entitlements** | capabilities: Keychain sharing, App Attest, push, associated domains |
| **`match` (fastlane)** | stores certs/profiles encrypted in a git repo → reproducible signing across machines/CI, no "works on my Mac" |
| **Manual vs automatic** | CI uses **manual** signing + `match` for determinism; automatic is fine locally |

```ruby
# fastlane/Fastfile
lane :beta do
  match(type: "appstore", readonly: true)        # pull signing assets
  build_app(scheme: "FinVault", export_method: "app-store")
  upload_to_testflight(skip_waiting_for_build_processing: true)
end
```

> **Gotcha for fintech:** entitlements like **App Attest** and **Keychain access groups** must be in the distribution profile, not just the dev one — a missing entitlement passes dev build, fails attestation in prod. Verify the *distribution* profile.

## 4. Secrets handling (FinVault's real pattern)

- Secrets live in **gitignored `Secrets.*.xcconfig`** (Razorpay test keys, base URLs) — commit `848a2ce`. Build injects them as `Info.plist`/build settings.
- **CI injects via env → generates the xcconfig at build time**; the file is never committed.
- **Only public/anon keys ship in the binary** (Supabase anon, Razorpay test key). Real secrets (`service_role`, AI provider key) live **server-side in Edge Functions** — that's the architectural reason AI is server-mediated.
- **Secret-scan gate** (gitleaks / `git-secrets`) in CI catches an accidental commit — FinVault already had a committed-secret incident (your STAR story #6), so this gate is the *fix*.

## 5. Phased rollout, the safety net architects insist on

- **TestFlight** → internal, then external testers; catch crashes before public.
- **App Store phased release** — 1% → 100% over 7 days; Apple auto-throttles by adoption.
- **The catch:** phased release **can't roll back a binary**. Once a user updates, they're on it. So the real kill switch is **server-side feature flags / remote config** (see `INTERVIEW-observability-rollout.md`) — you ship the binary dark and flip the flag. *Binary rollout is slow + irreversible; config rollout is instant + reversible. Architect ships behind a flag.*
- **Mandatory-update gate** — a min-supported-version check server-side to force-upgrade a build with a money bug.

## 6. Build config discipline

- **Debug / Release / (Staging)** — Release turns on optimizations, strips logs, **fails closed** (e.g. Razorpay `isEnabled = true` unconditional in Release — ROADMAP P0 #67).
- **`.xcconfig` over hardcoded build settings** — reviewable in git, no project.pbxproj merge hell.
- **dSYM upload** — symbolicate prod crashes (feeds the crash reporter, next doc).
- **Reproducible builds** — pin Xcode version (`.xcode-version`), pin SPM deps (`Package.resolved` committed) — the `iOSKit` pin is part of this.

## Rapid-fire Q&A

- **Q: How do you keep signing reproducible across CI machines?** `fastlane match` — encrypted certs/profiles in git, pulled read-only in CI. Kills "works on my Mac."
- **Q: Where do secrets go?** Gitignored xcconfig injected from CI env; only public keys in the binary; real secrets server-side. Secret-scan gate on every PR.
- **Q: Can you roll back an App Store release?** Not the binary (phased is one-way). Real rollback = server-side feature flag / kill switch; ship dark, flip config.
- **Q: What gates a PR in a money app?** Lint (strict) + build + unit/UI tests + secret scan + dep audit. All blocking, none advisory.
- **Q: Why does App Attest break in TestFlight but not Debug?** Entitlement/profile mismatch — attestation needs the capability in the *distribution* profile; verify entitlements per export method.
- **Q: How do you speed up CI?** Skip signing on sim tests (`CODE_SIGNING_ALLOWED=NO`), cache SPM/DerivedData, run unit + UI in parallel jobs, only sign on main/tag.

**What the interviewer tests:** do you own the commit→store path, understand signing well enough to debug a prod-only failure, and reach for *config rollback* the moment "what if the release is bad" comes up.
