# Architecture Decision Records (ADRs)

One file per significant, hard-to-reverse decision. An ADR is immutable once Accepted — to change a decision, write a new ADR that supersedes it.

Why: an architect leaves a **decision trail**, not just code. New hires read these to understand *why* the system looks the way it does, and interviewers read them as proof of judgment.

| ADR | Decision | Status |
|-----|----------|--------|
| [0001](./0001-manual-di-container.md) | Manual DI container over a framework | Accepted |
| [0002](./0002-server-mediated-money.md) | Money moves are server-mediated + atomic | Accepted |
| [0003](./0003-supabase-postgres-rls.md) | Supabase/Postgres + RLS over Firebase | Accepted |
| [0004](./0004-metrickit-first-observability.md) | MetricKit-first crash/metrics over a 3rd-party SDK | Accepted |
| [0005](./0005-remote-feature-flags.md) | Remote feature flags + kill-switch | Accepted |
| [0006](./0006-modularize-spm-packages.md) | Modularize into SPM packages | Accepted, implementation staged |

New ADR: copy `0000-template.md`, increment the number, add a row above.
