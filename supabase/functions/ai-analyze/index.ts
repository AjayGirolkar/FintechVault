// ai-analyze — server-side AI proxy.
//
// Holds the AI provider key server-side (Supabase Vault secret) so it never ships on device. The app
// sends only its Supabase JWT + a chat payload (messages + system prompt); this function calls the
// model and returns the text. Default provider is Anthropic Claude (most capable family); key is
// `ANTHROPIC_API_KEY`.
//
// Shape mirrors the iOS `AIProviding` contract (messages + systemPrompt) so it is a drop-in for the
// on-device providers. Returns a single JSON body for now — SSE streaming (TODO) is a follow-up that
// would need an async-sequence variant on `AIProviding`.

import { corsHeaders } from "../_shared/cors.ts";
import { authenticate } from "../_shared/auth.ts";
import { error, json } from "../_shared/http.ts";

interface ChatMessage {
  role: "user" | "assistant";
  content: string;
}

interface AnalyzeRequest {
  messages: ChatMessage[];
  system_prompt?: string;
  max_tokens?: number;
}

const MODEL = "claude-opus-4-8";
const DEFAULT_MAX_TOKENS = 1024;

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return error("method_not_allowed", 405);

  const ctx = await authenticate(req);
  if (!ctx) return error("unauthorized", 401);

  const apiKey = Deno.env.get("ANTHROPIC_API_KEY");
  if (!apiKey) return error("ai_provider_unconfigured", 503);

  let body: AnalyzeRequest;
  try {
    body = await req.json();
  } catch {
    return error("invalid_json", 400);
  }

  const messages = (body.messages ?? [])
    .filter((m) => (m.role === "user" || m.role === "assistant") && m.content?.trim())
    .map((m) => ({ role: m.role, content: m.content.trim() }));
  if (messages.length === 0) return error("missing_messages", 400);

  const maxTokens = Math.min(Math.max(body.max_tokens ?? DEFAULT_MAX_TOKENS, 1), 4096);

  const resp = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "x-api-key": apiKey,
      "anthropic-version": "2023-06-01",
    },
    body: JSON.stringify({
      model: MODEL,
      max_tokens: maxTokens,
      system: body.system_prompt?.trim() || undefined,
      messages,
    }),
  });

  if (!resp.ok) {
    const detail = await resp.text();
    return error(`ai_provider_error: ${detail.slice(0, 200)}`, 502);
  }

  const data = await resp.json();
  const text = (data.content ?? [])
    .filter((b: { type: string }) => b.type === "text")
    .map((b: { text: string }) => b.text)
    .join("\n");

  return json({ text, model: MODEL });
});
