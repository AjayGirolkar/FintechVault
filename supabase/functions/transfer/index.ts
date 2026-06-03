// transfer — server-mediated intra-user account transfer.
//
// Atomicity, balance checks, the two ledger rows, the audit event, and idempotency all live in the
// `execute_transfer` RPC (migration 0010) so they commit in one Postgres transaction. This gateway
// only authenticates, gates on App Attest, validates shape, and maps errors → HTTP.
//
// Never do the debit/credit as separate client writes — that is the whole reason this is an Edge
// Function and not direct PostgREST (see BACKEND_TODO.md § Cross-cutting + S8).

import { corsHeaders } from "../_shared/cors.ts";
import { authenticate } from "../_shared/auth.ts";
import { verifyAppAttest } from "../_shared/attest.ts";
import { error, json, statusForPgError } from "../_shared/http.ts";

interface TransferRequest {
  source_id: string;
  destination_id: string;
  amount_minor: number;
  currency: string;
  memo?: string | null;
  idempotency_key: string;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return error("method_not_allowed", 405);

  const attest = verifyAppAttest(req);
  if (!attest.ok) return error("attestation_required", 401, attest.reason);

  const ctx = await authenticate(req);
  if (!ctx) return error("unauthorized", 401);

  let body: TransferRequest;
  try {
    body = await req.json();
  } catch {
    return error("invalid_json", 400);
  }

  if (
    !body.source_id || !body.destination_id ||
    typeof body.amount_minor !== "number" || !body.currency ||
    !body.idempotency_key
  ) {
    return error("missing_fields", 400);
  }

  const { data, error: rpcError } = await ctx.client.rpc("execute_transfer", {
    p_source_id: body.source_id,
    p_destination_id: body.destination_id,
    p_amount_minor: Math.trunc(body.amount_minor),
    p_currency: body.currency,
    p_memo: body.memo ?? null,
    p_idempotency_key: body.idempotency_key,
  });

  if (rpcError) {
    return error(rpcError.message, statusForPgError(rpcError.message), rpcError.code);
  }
  return json(data, 200);
});
