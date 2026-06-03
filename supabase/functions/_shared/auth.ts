import { createClient, SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2";

export interface AuthedContext {
  userId: string;
  /** Client bound to the caller's JWT — RPCs run with the user's `auth.uid()`. */
  client: SupabaseClient;
}

/**
 * Resolves the signed-in user from the request's `Authorization: Bearer <jwt>` header and returns a
 * Supabase client scoped to that JWT. The RPCs in migration 0010 are SECURITY DEFINER but re-check
 * `auth.uid()` internally, so they must be called through this user-scoped client (not service role).
 * Returns `null` when there is no valid session.
 */
export async function authenticate(req: Request): Promise<AuthedContext | null> {
  const authHeader = req.headers.get("Authorization");
  if (!authHeader?.startsWith("Bearer ")) return null;

  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;

  const client = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data, error } = await client.auth.getUser();
  if (error || !data.user) return null;

  return { userId: data.user.id, client };
}

/** Service-role client for admin ops (e.g. account deletion). Never exposed to the device. */
export function adminClient(): SupabaseClient {
  return createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false, autoRefreshToken: false } },
  );
}
