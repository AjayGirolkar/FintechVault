// pay-bill — server-mediated bill payment (single-account debit).
//
// The ledger half (debit + transaction row + audit + idempotency) is the `execute_bill_payment` RPC
// (migration 0010). Real BBPS / biller-API settlement is stubbed here — wire the provider call
// BEFORE the RPC in a later pass, and only debit once the biller confirms.

import { corsHeaders } from "../_shared/cors.ts";
import { authenticate } from "../_shared/auth.ts";
import { verifyAppAttest } from "../_shared/attest.ts";
import { error, json, statusForPgError } from "../_shared/http.ts";

interface PayBillRequest {
  account_id: string;
  biller_name: string;
  consumer_number: string;
  amount_minor: number;
  currency: string;
  idempotency_key: string;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return error("method_not_allowed", 405);

  const attest = verifyAppAttest(req);
  if (!attest.ok) return error("attestation_required", 401, attest.reason);

  const ctx = await authenticate(req);
  if (!ctx) return error("unauthorized", 401);

  let body: PayBillRequest;
  try {
    body = await req.json();
  } catch {
    return error("invalid_json", 400);
  }

  if (
    !body.account_id || !body.biller_name || !body.consumer_number ||
    typeof body.amount_minor !== "number" || !body.currency || !body.idempotency_key
  ) {
    return error("missing_fields", 400);
  }

  // TODO: call the biller/BBPS provider here and only proceed on confirmation.

  const { data, error: rpcError } = await ctx.client.rpc("execute_bill_payment", {
    p_account_id: body.account_id,
    p_biller_name: body.biller_name,
    p_consumer_number: body.consumer_number,
    p_amount_minor: Math.trunc(body.amount_minor),
    p_currency: body.currency,
    p_idempotency_key: body.idempotency_key,
  });

  if (rpcError) {
    return error(rpcError.message, statusForPgError(rpcError.message), rpcError.code);
  }
  return json(data, 200);
});
