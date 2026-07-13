## What & why
<!-- One paragraph: what changes, what problem it solves. Link the issue. -->

## Architectural impact
- [ ] No new dependency direction violated (Features → Domain protocols only; never Data/Networking concretes)
- [ ] No raw colors/fonts in Features (use FinColors/FinTypography tokens)
- [ ] New money/PII path is biometric-gated + audited + server-authoritative
- [ ] Public API surface change is intentional (if a module boundary moved)

## Testing
- [ ] Unit tests added/updated
- [ ] Ran on iPhone 17 Pro sim
- [ ] UI test impact considered (unlock / transfer / logout)

## Security & secrets
- [ ] No secrets committed (anon/public keys only in app; real secrets server-side)
- [ ] Logs use os.Logger with `privacy:` redaction — no PAN/token/amount in cleartext

## Rollout
- [ ] Behind a feature flag if risky / new money flow
- [ ] ADR added/updated if this is an architectural decision (`Documentation/decisions/`)
