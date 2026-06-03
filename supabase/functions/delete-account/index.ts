// delete-account — user-initiated account deletion (Apple Guideline 5.1.1(v)).
//
// Writes an audit event, then hard-deletes the auth user via the service-role admin API. Every owned
// row cascades through `ON DELETE CASCADE` on `user_id`. The service-role key stays server-side.
//
// NOTE: a 30-day soft-delete/grace window (BACKEND_TODO.md S12) is the eventual target — that needs a
// `deleted_at` on profiles + a scheduled purge. This does an immediate hard delete for now.

import { corsHeaders } from "../_shared/cors.ts";
import { authenticate, adminClient } from "../_shared/auth.ts";
import { error, json } from "../_shared/http.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return error("method_not_allowed", 405);

  const ctx = await authenticate(req);
  if (!ctx) return error("unauthorized", 401);

  const admin = adminClient();

  // Best-effort audit trail before the row cascades away.
  await admin.from("audit_events").insert({
    user_id: ctx.userId,
    kind: "account_deletion_requested",
    outcome: "success",
    detail: "user-initiated account deletion",
  });

  const { error: delError } = await admin.auth.admin.deleteUser(ctx.userId);
  if (delError) return error(`deletion_failed: ${delError.message}`, 500);

  return json({ deleted: true });
});
