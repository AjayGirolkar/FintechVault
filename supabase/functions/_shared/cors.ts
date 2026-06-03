// Shared CORS headers. The app calls these functions directly (no browser preflight in production),
// but keeping CORS here lets the Supabase dashboard "Invoke" tool and local testing work.
export const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, idempotency-key, x-app-attest-assertion",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
