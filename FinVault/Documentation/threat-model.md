---
title: Threat Model — Money Transfer Flow (STRIDE)
status: living
last-updated: 2026-06-21
---

# Threat Model — Transfer Flow (STRIDE)

> One-page STRIDE pass over the highest-value flow (a money transfer). An architect ships a threat model, not just "we use Keychain." Scope: user taps Send → Edge Function → `execute_transfer` RPC.

## Assets
- User funds (account balances), JWT/session, biometric-gated keys, PAN/PII, audit trail integrity.

## Trust boundaries
1. Device ↔ app process (other apps, jailbreak)
2. App ↔ network (MITM, rogue CA)
3. Network ↔ Edge Function (auth, attestation)
4. Edge Function ↔ Postgres (RLS, service_role)

## STRIDE

| Threat | Vector | Mitigation (FinVault) | Residual / TODO |
|--------|--------|------------------------|-----------------|
| **S**poofing | stolen session, impersonated user | JWT bearer per request; biometric re-auth per money action; App Attest proves genuine app build | server-issued OTP still local (ROADMAP P0 #62) |
| **T**ampering | modified request body, swapped amount, modified binary | App Attest assertion over signed payload, re-verified server-side; TLS + SPKI pinning; RLS `WITH CHECK` | SPKI hash list empty (P0 #2) — pin real keys |
| **R**epudiation | "I never sent that" | append-only audit row committed inside the same txn as the transfer; immutable (no UPDATE policy) | redact PII in audit detail (#58) |
| **I**nfo disclosure | balance leak in app switcher, logs, screenshots, push | privacy shield on `.inactive` + 30s re-lock (App entry); `os.Logger` `privacy:` redaction; push carries no amounts; Keychain `…ThisDeviceOnly` | PAN held plaintext in `MaskedIdentifier` (#45) |
| **D**enial of service | retry storm, double-tap double-charge | Idempotency-Key dedup in `idempotency_keys` (service_role only); bounded backoff + jitter on idempotent calls only | rate-limit at Edge Function |
| **E**levation of privilege | client forges another user's row, escalates to service_role | RLS owner-only (`auth.uid() = user_id`); service_role never ships in app; real secrets server-side | audit RLS policies per table review |

## Defense-in-depth summary
Client security is layer 1 (Keychain, pinning, biometric, App Attest). The **server is the enforcement boundary**: RLS gates rows, the RPC owns atomicity, the Edge Function re-verifies attestation + JWT. A fully compromised client can still only touch its own rows and cannot create money.

## What I'd add next (priority)
1. Populate SPKI pins (P0 #2) — close the Tampering residual.
2. Server-issued OTP (P0 #62) — close the Spoofing residual.
3. Redact audit + PAN-in-memory (#58, #45) — close Info-disclosure residuals.
