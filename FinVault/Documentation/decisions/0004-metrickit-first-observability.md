# ADR-0004: MetricKit-first observability over a third-party crash SDK

- **Status:** Accepted
- **Date:** 2026-06-21
- **Deciders:** Ajay Girolkar

## Context
The app ships with no crash reporter (ROADMAP P0 #3). A regulated fintech is wary of sending diagnostic data to a third-party processor, and we want crash + launch + hang + hitch signals without adding an SDK.

## Decision
Adopt Apple **MetricKit** first (`MXMetricManagerSubscriber`): on-device aggregated crash diagnostics + performance metrics, delivered next-launch, with no third-party SDK and no data leaving to a vendor by default. Add Sentry/Crashlytics later only if real-time triage is needed, and route it through our own backend for data residency.

## Alternatives considered
| Option | Pros | Cons | Why not |
|--------|------|------|---------|
| Sentry/Crashlytics from day one | real-time, rich breadcrumbs, symbolication UI | third-party SDK + data-processing agreement; data leaves device | privacy/compliance cost not yet justified |
| OSLog only | zero dep | no crash stacks, no aggregated launch/hang metrics | insufficient to operate prod |

## Consequences
- Positive: crash + launch + hang + hitch with no vendor; privacy-friendly; pairs with OSSignposter spans (ROADMAP #75).
- Negative: next-launch delivery (not real-time); we own the upload/ingest path; dashboards are DIY.
- Commits us to: uploading dSYMs from CI for symbolication, and a backend ingest endpoint for `MXDiagnosticPayload`.
