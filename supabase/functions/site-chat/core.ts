// site-chat core: validation, CORS, prompt, model-output parsing and the request flow, with every outside thing
// (database, Gemini, Turnstile, clock) behind `Deps` so tests never touch a real service.

import {
  type BoSettings, buildPrompt, type Lead, type Parsed, parseModelOutput, plausibleContact, FALLBACK_REPLY, type GenParams, INJECTION_GUARD, type KnowledgeFile, RESPONSE_SCHEMA, resolveSettings,
  selectKnowledge, type Turn,
} from "../_shared/bo.ts";
export { FALLBACK_REPLY, INJECTION_GUARD, RESPONSE_SCHEMA };
export type { Turn };
export const RATE_REPLY = "You are sending messages quickly. Please wait a minute and try again, or write to contact@bondxtech.com.";
export const MAX_MESSAGE = 1000;
export const MAX_BODY = 8 * 1024;
export const HISTORY_LIMIT = 12;
export const IP_PER_MINUTE = 8;

const ORIGINS = new Set(["https://bondxtech.com", "https://www.bondxtech.com"]);
const PAGES_DEV = /^https:\/\/([a-z0-9-]+\.)*bondx-site\.pages\.dev$/;
const LOCAL = /^http:\/\/(localhost|127\.0\.0\.1)(:\d{1,5})?$/;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const VISITOR = /^[A-Za-z0-9_-]{8,64}$/;
const LOCALE = /^[A-Za-z]{2,3}([-_][A-Za-z0-9]{2,8})?$/;

export function allowedOrigin(origin: string | null): string | null {
  if (!origin) return null;
  return ORIGINS.has(origin) || PAGES_DEV.test(origin) || LOCAL.test(origin) ? origin : null;
}

export function corsHeaders(origin: string | null): Record<string, string> {
  const o = allowedOrigin(origin);
  if (!o) return {};
  return {
    "Access-Control-Allow-Origin": o,
    "Vary": "Origin",
    "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
    "Access-Control-Allow-Headers": "content-type, apikey, authorization, x-client-info",
    "Access-Control-Max-Age": "86400",
  };
}

/** Bo's prompt for the given core facts (and optional owner settings / file text). See _shared/bo.ts. */
export function systemPrompt(knowledge: string, settings: Partial<BoSettings> = {}, filesText = ""): string {
  return buildPrompt({ enabled: true, daily_message_cap: 0, per_session_cap: 0, notify_email: null, ...settings, system_knowledge: knowledge }, filesText);
}

export { parseModelOutput, plausibleContact };
export type { Lead, Parsed };

export function uaFamily(ua: string | null): string {
  const u = ua ?? "";
  const mobile = /Mobile|Android|iPhone/i.test(u) ? " mobile" : "";
  const f = /bot|crawl|spider/i.test(u) ? "bot" : /Edg\//.test(u) ? "Edge" : /OPR\/|Opera/.test(u) ? "Opera"
    : /Firefox\//.test(u) ? "Firefox" : /Chrome\/|CriOS/.test(u) ? "Chrome" : /Safari\//.test(u) ? "Safari" : "other";
  return f + mobile;
}

export type Input = { session_id: string | null; visitor_id: string; message: string; page_url: string | null; locale: string | null; turnstile_token: string | null };

/** Validates the body; returns the cleaned input or an error code. */
export function validateInput(b: unknown): { ok: true; input: Input } | { ok: false; code: string } {
  if (!b || typeof b !== "object" || Array.isArray(b)) return { ok: false, code: "invalid_input" };
  const o = b as Record<string, unknown>;
  if (typeof o.visitor_id !== "string" || !VISITOR.test(o.visitor_id)) return { ok: false, code: "invalid_input" };
  if (typeof o.message !== "string") return { ok: false, code: "invalid_input" };
  const message = o.message.replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f]/g, "").trim();
  if (!message) return { ok: false, code: "invalid_input" };
  if ([...message].length > MAX_MESSAGE) return { ok: false, code: "too_long" };
  if (o.session_id != null && (typeof o.session_id !== "string" || !UUID.test(o.session_id))) return { ok: false, code: "invalid_input" };
  const page = typeof o.page_url === "string" && /^https?:\/\//i.test(o.page_url) ? o.page_url.slice(0, 500) : null;
  const locale = typeof o.locale === "string" && LOCALE.test(o.locale) ? o.locale : null;
  const ts = typeof o.turnstile_token === "string" && o.turnstile_token.length > 0 && o.turnstile_token.length <= 2048 ? o.turnstile_token : null;
  return { ok: true, input: { session_id: (o.session_id as string | null) ?? null, visitor_id: o.visitor_id, message, page_url: page, locale, turnstile_token: ts } };
}

export type Settings = BoSettings;
export type Session = { id: string; visitor_id: string; status: string; lead_name: string | null; lead_clinic: string | null; lead_contact: string | null; lead_captured_at: string | null };

export interface Deps {
  settings(): Promise<Settings | null>;
  turnstileSecret: string | null;
  verifyTurnstile(token: string, ip: string): Promise<boolean>;
  ipHash(ip: string): Promise<string>;
  countRecentByIp(ipHash: string, sinceIso: string): Promise<number>;
  countVisitorToday(): Promise<number>;
  countVisitorInSession(sessionId: string): Promise<number>;
  loadSession(id: string): Promise<Session | null>;
  createSession(f: { visitor_id: string; page_url: string | null; locale: string | null; user_agent_family: string; ip_hash: string }): Promise<Session>;
  addMessage(m: { session_id: string; role: "visitor" | "assistant" | "system"; content: string; tokens_in?: number; tokens_out?: number }): Promise<void>;
  recentTurns(sessionId: string, limit: number): Promise<Turn[]>;
  updateSession(id: string, patch: Record<string, unknown>, addMessages: number): Promise<void>;
  /** Enabled knowledge files (text), read with the settings and cached by the caller. */
  files?(): Promise<KnowledgeFile[]>;
  generate(system: string, turns: Turn[], params: GenParams): Promise<{ text: string; tokensIn: number; tokensOut: number }>;
  now(): Date;
}

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json", "cache-control": "no-store" } });

const clientIp = (req: Request) =>
  req.headers.get("cf-connecting-ip") || (req.headers.get("x-forwarded-for") ?? "").split(",")[0].trim() ||
  req.headers.get("x-real-ip") || "";

export function createHandler(deps: Deps) {
  const inner = async (req: Request): Promise<Response> => {
    if (req.method === "GET") {
      const g = await deps.settings();
      return json(200, { enabled: g?.enabled === true, greeting: resolveSettings(g ?? { enabled: false, system_knowledge: "", daily_message_cap: 0, per_session_cap: 0, notify_email: null }).greeting });
    }
    if (req.method !== "POST") return json(405, { code: "method_not_allowed" });
    const raw = await req.text();
    if (raw.length > MAX_BODY) return json(413, { code: "too_large" });
    let parsed: unknown;
    try {
      parsed = JSON.parse(raw);
    } catch {
      return json(400, { code: "invalid_input" });
    }
    const v = validateInput(parsed);
    if (!v.ok) return json(400, { code: v.code });
    const input = v.input;

    const settings = await deps.settings();
    const cfg = resolveSettings(settings ?? { enabled: false, system_knowledge: "", daily_message_cap: 0, per_session_cap: 0, notify_email: null });
    if (!settings || !settings.enabled) return json(200, { session_id: null, reply: FALLBACK_REPLY, lead_captured: false, capped: true });

    const ip = clientIp(req) || "unknown";
    if (deps.turnstileSecret) {
      const ok = input.turnstile_token ? await deps.verifyTurnstile(input.turnstile_token, ip).catch(() => false) : false;
      if (!ok) return json(403, { code: "turnstile_failed", reply: FALLBACK_REPLY });
    }

    const now = deps.now();
    const ipHash = await deps.ipHash(ip);
    if ((await deps.countRecentByIp(ipHash, new Date(now.getTime() - 60_000).toISOString())) >= cfg.per_minute_cap) {
      return json(429, { code: "rate_limited", reply: RATE_REPLY });
    }
    if ((await deps.countVisitorToday()) >= settings.daily_message_cap) {
      return json(200, { session_id: input.session_id, reply: FALLBACK_REPLY, lead_captured: false, capped: true });
    }

    let session = input.session_id ? await deps.loadSession(input.session_id) : null;
    if (session && session.visitor_id !== input.visitor_id) session = null;
    if (session && (await deps.countVisitorInSession(session.id)) >= settings.per_session_cap) {
      return json(200, { session_id: session.id, reply: FALLBACK_REPLY, lead_captured: session.lead_captured_at !== null, capped: true });
    }
    session ??= await deps.createSession({
      visitor_id: input.visitor_id, page_url: input.page_url, locale: input.locale,
      user_agent_family: uaFamily(req.headers.get("user-agent")), ip_hash: ipHash,
    });

    await deps.addMessage({ session_id: session.id, role: "visitor", content: input.message });
    const turns = await deps.recentTurns(session.id, cfg.history_limit);

    let reply = FALLBACK_REPLY;
    let lead: Lead | null = null;
    let tin = 0, tout = 0;
    let failed = false;
    try {
      const files = deps.files ? await deps.files().catch(() => []) : [];
      const filesText = selectKnowledge(files, input.message);
      const g = await deps.generate(buildPrompt(settings, filesText), turns, {
        model: cfg.model ?? "", temperature: cfg.temperature, maxTokens: cfg.max_tokens,
      });
      const p = parseModelOutput(g.text);
      if (!p) failed = true;
      else {
        reply = p.reply;
        lead = cfg.collect_leads ? p.lead : null;
        tin = g.tokensIn;
        tout = g.tokensOut;
      }
    } catch {
      failed = true;
    }

    await deps.addMessage(failed
      ? { session_id: session.id, role: "system", content: "model_error: fallback reply sent" }
      : { session_id: session.id, role: "assistant", content: reply, tokens_in: tin, tokens_out: tout });
    const patch: Record<string, unknown> = { last_message_at: now.toISOString() };
    if (lead) {
      patch.lead_name = lead.name || session.lead_name;
      patch.lead_clinic = lead.clinic || session.lead_clinic;
      patch.lead_contact = lead.contact;
      patch.lead_captured_at = session.lead_captured_at ?? now.toISOString();
      patch.status = "lead";
    } else if (session.status === "closed") {
      patch.status = session.lead_captured_at ? "lead" : "open";
    }
    await deps.updateSession(session.id, patch, 2);
    return json(200, { session_id: session.id, reply, lead_captured: lead !== null || session.lead_captured_at !== null });
  };

  return async (req: Request): Promise<Response> => {
    const origin = req.headers.get("origin");
    const cors = corsHeaders(origin);
    const allowed = Object.keys(cors).length > 0;
    if (origin && !allowed) return json(403, { code: "origin_not_allowed" });
    if (req.method === "OPTIONS") return new Response(null, { status: allowed ? 204 : 403, headers: cors });
    let res: Response;
    try {
      res = await inner(req);
    } catch {
      res = json(500, { code: "server_error", reply: FALLBACK_REPLY });
    }
    const h = new Headers(res.headers);
    for (const [k, val] of Object.entries(cors)) h.set(k, val);
    return new Response(res.body, { status: res.status, headers: h });
  };
}
