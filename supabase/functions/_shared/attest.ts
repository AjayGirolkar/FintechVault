// App Attest verification gate for sensitive mutations.
//
// STUBBED VERIFIER (parity with the iOS `AppAttestService`, which boots `.degraded` on simulator /
// unsupported devices). Production must replace `verifyAppAttest` with a real assertion check
// (Apple App Attest server flow — verify the assertion signature against the stored public key and
// the payload hash, increment + check the counter). See S8/S9 in BACKEND_TODO.md.
//
// Behaviour today: if `APP_ATTEST_ENFORCED=true` is set as a function secret, a missing assertion
// header is rejected; otherwise the header is logged and allowed through (degraded). This lets the
// gateway be wired now and hardened later without touching call sites.

export interface AttestResult {
  ok: boolean;
  degraded: boolean;
  reason?: string;
}

export function verifyAppAttest(req: Request): AttestResult {
  const enforced = Deno.env.get("APP_ATTEST_ENFORCED") === "true";
  const assertion = req.headers.get("X-App-Attest-Assertion");

  if (!assertion) {
    if (enforced) return { ok: false, degraded: false, reason: "missing_assertion" };
    return { ok: true, degraded: true, reason: "no_assertion_unenforced" };
  }

  // TODO(S9): real Apple App Attest assertion verification against the device public key + counter.
  return { ok: true, degraded: true, reason: "stub_verifier" };
}
