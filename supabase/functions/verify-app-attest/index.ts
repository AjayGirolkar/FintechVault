// verify-app-attest — standalone App Attest verification endpoint.
//
// Takes a device attestation/assertion + the payload hash it signed, and returns whether it is
// valid. Today this delegates to the STUB verifier (parity with the iOS `AppAttestService`, which
// degrades on simulator). Production must implement Apple's App Attest server flow here:
//   1. On first attest: verify the attestation certificate chain to Apple's App Attest root,
//      confirm the key id, store the public key + initial counter.
//   2. On each assertion: verify the signature over (authenticatorData || SHA256(clientData)),
//      check the rpId hash, and that the counter strictly increased.
// See BACKEND_TODO.md S9.

import { corsHeaders } from "../_shared/cors.ts";
import { authenticate } from "../_shared/auth.ts";
import { error, json } from "../_shared/http.ts";

interface AttestRequest {
  key_id: string;
  assertion: string; // base64
  payload_hash: string; // base64 SHA-256 of the signed payload
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return error("method_not_allowed", 405);

  const ctx = await authenticate(req);
  if (!ctx) return error("unauthorized", 401);

  let body: AttestRequest;
  try {
    body = await req.json();
  } catch {
    return error("invalid_json", 400);
  }
  if (!body.key_id || !body.assertion || !body.payload_hash) {
    return error("missing_fields", 400);
  }

  // TODO(S9): real verification. Stub accepts but flags as degraded.
  return json({ verified: true, degraded: true, reason: "stub_verifier" });
});
