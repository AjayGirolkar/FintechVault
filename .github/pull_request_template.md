## What & why
<!-- 1–3 lines. Link the issue. -->

## How tested
<!-- Tests added, or what you ran (sim / device). -->

## Risk check — tick only what applies, delete the rest
- [ ] Touches money/PII/security path → biometric-gated, audited, `privacy:`-redacted logs
- [ ] Crosses a layer boundary or adds a dependency → ADR in `Documentation/decisions/`
- [ ] Risky rollout → behind a feature flag
- [ ] No secrets committed (anon/public keys only)
