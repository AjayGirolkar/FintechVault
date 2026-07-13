# ADR-0005: Remote feature flags + kill-switch

- **Status:** Accepted
- **Date:** 2026-06-21
- **Deciders:** Ajay Girolkar

## Context
There is no way to disable a flow without an App Store update (ROADMAP P0 #4). App Store phased release cannot roll back a binary. We need to decouple deploy from release and have an instant kill-switch for a money flow.

## Decision
A `FeatureFlagProviding` abstraction backed by a `feature_flags` Supabase table behind an Edge Function, fetched at launch + refreshed, cached on device with a TTL and **safe defaults that fail toward the safe state** (kill-switches default to "killed" if config can't load for a money flow).

## Alternatives considered
| Option | Pros | Cons | Why not |
|--------|------|------|---------|
| LaunchDarkly/Firebase Remote Config | mature, targeting UI | third-party dep + data sharing; cost | we already have Supabase + want no extra vendor |
| Compile-time flags | simple | requires a new binary to change — defeats the purpose | no runtime control |

## Consequences
- Positive: ship dark + flip live; instant kill-switch without an app update; gradual 1%→100% rollout; min-version gate for forced upgrade.
- Negative: a flag-evaluation seam at every gated call; flag debt to clean up; offline default policy to reason about.
- Commits us to: wiring `RemoteFeatureFlagProvider` into `AppContainer` and gating new risky flows behind a flag (PR template enforces this).
