import { corsHeaders } from "./cors.ts";

/** JSON success/error envelope helpers — every function returns through these. */
export function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

export function error(message: string, status = 400, code?: string): Response {
  return json({ error: message, code: code ?? message }, status);
}

/** Maps a Postgres RPC error (raised via `using errcode`) onto an HTTP status. */
export function statusForPgError(message: string): number {
  const m = message.toLowerCase();
  if (m.includes("unauthorized")) return 401;
  if (m.includes("not_found")) return 404;
  if (m.includes("in_progress")) return 409; // idempotency replay still settling
  if (
    m.includes("insufficient_funds") ||
    m.includes("amount_must_be_positive") ||
    m.includes("same_account") ||
    m.includes("currency") ||
    m.includes("unsupported")
  ) {
    return 422;
  }
  return 400;
}
