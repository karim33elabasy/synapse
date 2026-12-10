// site-chat: the visitor chat ("Bo") on bondxtech.com. Public (deploy with --no-verify-jwt); it checks its callers itself:
// origin allow-list, body limits, Turnstile (only when TURNSTILE_SECRET is set), per-IP-hash rate, per-session and daily caps.
// Only this function (service role) touches site_chat_*. The Gemini key comes from Vault (ai_key) and the model from
// ai_settings.model, like sites-ai. Env: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY (provided), optional TURNSTILE_SECRET,
// CHAT_IP_SALT (hash salt; falls back to a keyed hash of the service key).
import { createClient } from "npm:@supabase/supabase-js@2";
import { createHandler, type Deps, type Session, type Settings, type Turn } from "./core.ts";

const GEMINI = "https://generativelanguage.googleapis.com/v1beta/models";
const MODEL = /^[a-z0-9][a-z0-9.\-]{2,79}$/;
import { RESPONSE_SCHEMA } from "./core.ts";

const url = Deno.env.get("SUPABASE_URL") ?? "";
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const db = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
const turnstileSecret = (Deno.env.get("TURNSTILE_SECRET") ?? "").trim() || null;
const SESSION_COLS = "id, visitor_id, status, lead_name, lead_clinic, lead_contact, lead_captured_at";

async function hmac(key: string, data: string): Promise<string> {
  const k = await crypto.subtle.importKey("raw", new TextEncoder().encode(key), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const sig = new Uint8Array(await crypto.subtle.sign("HMAC", k, new TextEncoder().encode(data)));
  return [...sig].map((b) => b.toString(16).padStart(2, "0")).join("");
}

const deps: Deps = {
  turnstileSecret,
  async settings() {
    const { data } = await db.from("site_chat_settings").select("enabled, system_knowledge, daily_message_cap, per_session_cap, notify_email").eq("id", 1).maybeSingle();
    return (data as Settings | null) ?? null;
  },
  async verifyTurnstile(token, ip) {
    const r = await fetch("https://challenges.cloudflare.com/turnstile/v0/siteverify", {
      method: "POST",
      body: new URLSearchParams({ secret: turnstileSecret!, response: token, remoteip: ip }),
    });
    return ((await r.json()) as { success?: boolean }).success === true;
  },
  ipHash: (ip) => hmac(Deno.env.get("CHAT_IP_SALT") || `salt:${serviceKey}`, ip),
  async countRecentByIp(ipHash, since) {
    // visitor messages sent from this hash in the window (messages -> sessions.ip_hash)
    const { data: ss } = await db.from("site_chat_sessions").select("id").eq("ip_hash", ipHash).gte("last_message_at", since);
    const ids = (ss ?? []).map((s: { id: string }) => s.id);
    if (!ids.length) return 0;
    const { count } = await db.from("site_chat_messages").select("id", { count: "exact", head: true })
      .in("session_id", ids).eq("role", "visitor").gte("created_at", since);
    return count ?? 0;
  },
  async countVisitorToday() {
    const d = new Date();
    d.setUTCHours(0, 0, 0, 0);
    const { count } = await db.from("site_chat_messages").select("id", { count: "exact", head: true }).eq("role", "visitor").gte("created_at", d.toISOString());
    return count ?? 0;
  },
  async countVisitorInSession(id) {
    const { count } = await db.from("site_chat_messages").select("id", { count: "exact", head: true }).eq("session_id", id).eq("role", "visitor");
    return count ?? 0;
  },
  async loadSession(id) {
    const { data } = await db.from("site_chat_sessions").select(SESSION_COLS).eq("id", id).maybeSingle();
    return (data as Session | null) ?? null;
  },
  async createSession(f) {
    const { data, error } = await db.from("site_chat_sessions").insert(f).select(SESSION_COLS).single();
    if (error) throw error;
    return data as Session;
  },
  async addMessage(m) {
    const { error } = await db.from("site_chat_messages").insert(m);
    if (error) throw error;
  },
  async recentTurns(id, limit) {
    const { data } = await db.from("site_chat_messages").select("role, content").eq("session_id", id)
      .in("role", ["visitor", "assistant"]).order("created_at", { ascending: false }).limit(limit);
    return ((data ?? []) as Turn[]).reverse();
  },
  async updateSession(id, patch, add) {
    const { data } = await db.from("site_chat_sessions").select("message_count").eq("id", id).maybeSingle();
    const n = ((data as { message_count?: number } | null)?.message_count ?? 0) + add;
    await db.from("site_chat_sessions").update({ ...patch, message_count: n }).eq("id", id);
  },
  async generate(system, turns) {
    const { data: key } = await db.rpc("ai_key");
    if (typeof key !== "string" || key.length < 20) throw new Error("no_key");
    const { data: s } = await db.from("ai_settings").select("model").eq("id", 1).maybeSingle();
    const model = String((s as { model?: string } | null)?.model ?? "");
    if (!MODEL.test(model)) throw new Error("bad_model");
    // Gemini wants alternating turns starting with the user.
    const contents: { role: string; parts: { text: string }[] }[] = [];
    for (const t of turns) {
      const role = t.role === "visitor" ? "user" : "model";
      const last = contents[contents.length - 1];
      if (last && last.role === role) last.parts[0].text += "\n" + t.content;
      else contents.push({ role, parts: [{ text: t.content }] });
    }
    while (contents.length && contents[0].role !== "user") contents.shift();
    const ctrl = new AbortController();
    const timer = setTimeout(() => ctrl.abort(), 25_000);
    try {
      const res = await fetch(`${GEMINI}/${model}:generateContent`, {
        method: "POST",
        signal: ctrl.signal,
        headers: { "content-type": "application/json", "x-goog-api-key": key },
        body: JSON.stringify({
          systemInstruction: { parts: [{ text: system }] },
          contents,
          generationConfig: { temperature: 0.4, maxOutputTokens: 800, responseMimeType: "application/json", responseSchema: RESPONSE_SCHEMA },
        }),
      });
      if (!res.ok) throw new Error(`model_http_${res.status}`);
      const p = await res.json() as {
        candidates?: { content?: { parts?: { text?: string; thought?: boolean }[] } }[];
        usageMetadata?: { promptTokenCount?: number; candidatesTokenCount?: number };
      };
      const text = (p.candidates?.[0]?.content?.parts ?? []).filter((x) => !x.thought).map((x) => x.text ?? "").join("");
      return { text, tokensIn: Number(p.usageMetadata?.promptTokenCount ?? 0), tokensOut: Number(p.usageMetadata?.candidatesTokenCount ?? 0) };
    } finally {
      clearTimeout(timer);
    }
  },
  now: () => new Date(),
};

Deno.serve(createHandler(deps));
