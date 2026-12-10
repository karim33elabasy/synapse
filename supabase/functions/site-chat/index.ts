// site-chat: the visitor chat ("Bo") on bondxtech.com. Public (deploy with --no-verify-jwt); it checks its callers itself:
// origin allow-list, body limits, Turnstile (only when TURNSTILE_SECRET is set), per-IP-hash rate, per-session and daily caps.
// Only this function (service role) touches site_chat_*. The Gemini key comes from Vault (ai_key) and the model from
// ai_settings.model, like sites-ai. Env: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY (provided), optional TURNSTILE_SECRET,
// CHAT_IP_SALT (hash salt; falls back to a keyed hash of the service key).
import { createClient } from "npm:@supabase/supabase-js@2";
import { createHandler, type Deps, type Session, type Settings, type Turn } from "./core.ts";

import { callGemini, type KnowledgeFile } from "../_shared/bo.ts";

const url = Deno.env.get("SUPABASE_URL") ?? "";
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const db = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
const turnstileSecret = (Deno.env.get("TURNSTILE_SECRET") ?? "").trim() || null;
const SETTINGS_COLS = "enabled, system_knowledge, daily_message_cap, per_session_cap, notify_email, persona, always_rules, never_rules, greeting, " +
  "reply_in_visitor_language, offer_demo, collect_leads, allow_emoji, model, temperature, max_tokens, history_limit, per_minute_cap";
const CACHE_MS = 30_000;
let cache: { at: number; settings: Settings | null; files: KnowledgeFile[] } | null = null;

/** Settings and the enabled knowledge files, read at most every 30 seconds per isolate (a console change shows within that). */
async function loadCached() {
  if (cache && Date.now() - cache.at < CACHE_MS) return cache;
  const { data } = await db.from("site_chat_settings").select(SETTINGS_COLS).eq("id", 1).maybeSingle();
  const { data: rows } = await db.from("site_chat_files").select("name, content").eq("enabled", true).eq("status", "ready")
    .order("created_at", { ascending: true }).limit(60);
  const n = { at: Date.now(), settings: (data as Settings | null) ?? null,
    files: ((rows ?? []) as { name: string; content: string }[]).map((r) => ({ name: r.name, text: r.content })) };
  cache = n;
  return n;
}
const SESSION_COLS = "id, visitor_id, status, lead_name, lead_clinic, lead_contact, lead_captured_at";

async function hmac(key: string, data: string): Promise<string> {
  const k = await crypto.subtle.importKey("raw", new TextEncoder().encode(key), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const sig = new Uint8Array(await crypto.subtle.sign("HMAC", k, new TextEncoder().encode(data)));
  return [...sig].map((b) => b.toString(16).padStart(2, "0")).join("");
}

const deps: Deps = {
  turnstileSecret,
  async settings() {
    return (await loadCached()).settings;
  },
  async files() {
    return (await loadCached()).files;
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
  async generate(system, turns, params) {
    const { data: key } = await db.rpc("ai_key");
    if (typeof key !== "string" || key.length < 20) throw new Error("no_key");
    let model = params.model;
    if (!model) {
      const { data: s } = await db.from("ai_settings").select("model").eq("id", 1).maybeSingle();
      model = String((s as { model?: string } | null)?.model ?? "");
    }
    return await callGemini(key, system, turns, { model, temperature: params.temperature, maxTokens: params.maxTokens });
  },
  now: () => new Date(),
};

Deno.serve(createHandler(deps));
