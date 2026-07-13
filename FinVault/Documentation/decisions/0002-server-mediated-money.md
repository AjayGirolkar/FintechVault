# ADR-0002: Money moves are server-mediated and atomic

- **Status:** Accepted
- **Date:** 2026-06-08
- **Deciders:** Ajay Girolkar

## Context
A transfer is debit + credit + two ledger rows + an audit row. Doing this as multiple client writes risks half-transfers, double-charges on retry, and an unauditable trail. The client is untrusted.

## Decision
The client never writes both legs. A transfer is one POST to an Edge Function gateway that calls a single Postgres RPC (`execute_transfer`) wrapping BEGIN/COMMIT. Idempotency-Key dedups retries; the audit row commits inside the same transaction.

## Alternatives considered
| Option | Pros | Cons | Why not |
|--------|------|------|---------|
| Two client writes (debit then credit) | simple | non-atomic; a crash leaves money missing | unacceptable for money |
| Client transaction via PostgREST | fewer hops | no multi-row atomicity from the client; trusts client | violates "client is untrusted" |
| Edge Function does the SQL inline | one tier | logic split across function + ad-hoc SQL, no single atomic unit | RPC keeps atomicity in one place |

## Consequences
- Positive: no half-transfers; safe retries; client validation is UX only; audit guaranteed; RLS is the backstop.
- Negative: more moving parts (function + RPC + idempotency table); harder local testing — mitigated by Mock repos.
- Commits us to: any new money flow (recharge, request-money — ROADMAP #39) follows the same template.
