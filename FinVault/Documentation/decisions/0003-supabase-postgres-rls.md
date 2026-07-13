# ADR-0003: Supabase (Postgres + RLS) over Firebase

- **Status:** Accepted
- **Date:** 2026-06-08
- **Deciders:** Ajay Girolkar

## Context
A fintech needs strict ownership, relational integrity, multi-row transactions, and an auditable trail. We need a backend an iOS-led team can run without a separate backend hire.

## Decision
Supabase: managed Postgres + auto PostgREST + Auth (JWT) + Edge Functions, with Row-Level Security on every user table (`auth.uid() = user_id`).

## Alternatives considered
| Option | Pros | Cons | Why not |
|--------|------|------|---------|
| Firebase/Firestore | fast real-time, easy SDK | NoSQL, weak relational integrity, no SQL transactions, security rules less expressive than RLS | money needs relational + transactions |
| Custom backend (Vapor/Node) | full control | a whole service to build + run | too much for an iOS-led project now |
| CloudKit | Apple-native, free | poor cross-platform, weak server-side logic | not viable for a server-authoritative ledger |

## Consequences
- Positive: real SQL, RLS as a hard ownership backstop, ordered checked-in migrations, money in integer minor units.
- Negative: vendor coupling; Edge Functions in Deno/TS (a second language); RLS policy review burden.
- Commits us to: RLS-on for every user table and the migration discipline (single-concern, ordered).
