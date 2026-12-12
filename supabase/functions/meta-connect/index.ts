// meta-connect (specs/028 US1): one-click connection of a clinic's WhatsApp number, Facebook Page and Instagram
// account through BondX's Meta app (Tech Provider). Deployed with verify_jwt = false: each action checks its caller.
//
// From the app (the member's own session, settings.clinic):
//   start {org_id}               -> { url, session_id }: a single-use 15-minute session; the browser opens url.
//   status {org_id}              -> the clinic's last attempt (the app polls it while the browser is open).
//   health {org_id}              -> reads every embedded connection of the clinic from Meta now ("Check now").
//   disconnect {org_id, channels[], reason} -> unsubscribes, removes the tokens from Vault, keeps conversations.
// From the connect page (web/meta/connect.html; it holds the session id and secret from the URL fragment):
//   session {sid, secret}        -> what the page needs to open Meta's window (app id, config ids, clinic name).
//   exchange {sid, secret, code, waba_id?, phone_number_id?} -> code exchanged on the server and the assets
//                                   discovered; NOTHING is attached yet: the tokens wait in Vault (15 minutes) and
//                                   the names (business, number, Page, Instagram) go to the app (H2).
// From the app again (the SAME member who started, settings.clinic):
//   confirm {org_id, session_id} -> after the owner saw the names in the app: webhooks subscribed, number
//                                   registered, tokens saved for the clinic.
//   cancel {org_id, session_id}  -> the held tokens are dropped.
// From the minute tick (x-engine-secret): health_all -> every embedded connection, once a day.
// Tokens never leave this function except to Meta; answers carry codes only.
import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";
import { withCors } from "../_shared/cors.ts";
import { graphCode, sha256Hex } from "../_shared/meta_platform.ts";
import { readHealth } from "../_shared/wa_health.ts";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const ID = /^[0-9]{5,30}$/;
const PAGE_FIELDS = "messages,messaging_postbacks,message_deliveries,message_reads,messaging_referrals,feed";

type Cfg = { app_id: string | null; es_config_id: string | null; fb_config_id: string | null; graph_version: string;
  connect_url: string; app_secret: string | null; verify_token: string };

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json", "cache-control": "no-store" } });
const fail = (status: number, code: string) => json(status, { code });

async function config(admin: SupabaseClient): Promise<Cfg> {
  const { data } = await admin.rpc("meta_app_config");
  const c = (data ?? {}) as Cfg;
  return {
    ...c,
    app_id: Deno.env.get("META_APP_ID") || c.app_id,
    app_secret: Deno.env.get("META_APP_SECRET") || c.app_secret,
    graph_version: c.graph_version || "v26.0",
  };
}

async function graph(cfg: Cfg, path: string, token: string | null, init?: RequestInit & { form?: Record<string, string> }) {
  const url = `https://graph.facebook.com/${cfg.graph_version}/${path}`;
  const headers: Record<string, string> = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  let body = init?.body;
  if (init?.form) {
    headers["content-type"] = "application/x-www-form-urlencoded";
    body = new URLSearchParams(init.form).toString();
  } else if (body) {
    headers["content-type"] = "application/json";
  }
  try {
    const res = await fetch(url, { method: init?.method ?? "GET", headers, body, signal: AbortSignal.timeout(20_000) });
    const payload = await res.json().catch(() => ({}));
    return { ok: res.ok, payload: payload as Record<string, unknown> };
  } catch (_) {
    return { ok: false, payload: { error: { code: 2 } } as Record<string, unknown> };
  }
}

Deno.serve(withCors(async (req: Request) => {
  try {
    if (req.method !== "POST") return fail(405, "method_not_allowed");
    const url = Deno.env.get("SUPABASE_URL")!;
    const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    let body: Record<string, unknown> = {};
    try {
      body = await req.json();
    } catch {
      return fail(400, "invalid_input");
    }
    const action = String(body.action ?? "");

    const engine = req.headers.get("x-engine-secret");
    if (engine !== null) {
      if (engine.length < 32) return fail(401, "not_allowed");
      const { data: ok } = await admin.rpc("engine_secret_ok", { p_secret: engine });
      if (ok !== true) return fail(401, "not_allowed");
      if (action !== "health_all") return fail(400, "invalid_input");
      return json(200, await healthRun(admin, await config(admin), null));
    }

    if (action === "session" || action === "exchange") return await pageAction(admin, action, body);

    // The member's own session.
    const caller = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: u, error: ue } = await caller.auth.getUser();
    if (ue || !u.user) return fail(401, "not_allowed");
    const org = String(body.org_id ?? "");
    if (!UUID.test(org)) return fail(400, "invalid_input");
    const { data: allowed } = await caller.rpc("has_permission", { p_org_id: org, p_key: "settings.clinic" });
    const { data: member } = await caller.rpc("my_member_id", { p_org_id: org });
    if (allowed !== true || typeof member !== "string") return fail(403, "not_allowed");
    const cfg = await config(admin);

    if (action === "start") {
      if (!cfg.app_id || !cfg.es_config_id || !cfg.app_secret) return fail(409, "not_configured");
      const secret = [...crypto.getRandomValues(new Uint8Array(24))].map((b) => b.toString(16).padStart(2, "0")).join("");
      const { data: sid, error } = await admin.rpc("meta_session_start", {
        p_org: org, p_member: member, p_hash: await sha256Hex(secret),
      });
      if (error) return fail(error.message?.includes("limited") ? 429 : 400, error.message?.includes("limited") ? "limited" : "not_allowed");
      return json(200, { session_id: sid, url: `${cfg.connect_url}#s=${sid}.${secret}` });
    }
    if (action === "confirm" || action === "cancel") {
      const sid = String(body.session_id ?? "");
      if (!UUID.test(sid)) return fail(400, "invalid_input");
      if (action === "cancel") {
        await admin.rpc("meta_session_cancel", { p_id: sid, p_org: org, p_member: member });
        return json(200, { ok: true });
      }
      // Only the member who started the connection, in the clinic it was started for, while it waits (H2).
      const { data: held, error } = await admin.rpc("meta_session_take", { p_id: sid, p_org: org, p_member: member });
      if (error || !held) return fail(409, "expired");
      const result = await attach(admin, cfg, org, member, held as Assets);
      await admin.rpc("meta_session_finish", {
        p_id: sid, p_ok: result.ok, p_result: result, p_error: result.ok ? null : String(result.code ?? "failed"),
      });
      return json(result.ok ? 200 : 409, result);
    }
    if (action === "status") {
      const { data } = await caller.rpc("meta_session_status", { p_org: org });
      return json(200, { session: data ?? null });
    }
    if (action === "health") return json(200, await healthRun(admin, cfg, org));
    if (action === "disconnect") {
      const channels = (Array.isArray(body.channels) ? body.channels : []).map(String)
        .filter((c) => ["whatsapp", "messenger", "instagram"].includes(c));
      if (channels.length === 0) return fail(400, "invalid_input");
      await unsubscribe(admin, cfg, org, channels);
      await admin.rpc("meta_platform_disconnect", {
        p_org: org, p_member: member, p_channels: channels, p_reason: String(body.reason ?? "").slice(0, 100),
      });
      return json(200, { ok: true });
    }
    return fail(400, "invalid_input");
  } catch (_) {
    return fail(500, "server_error");
  }
}));

// ---------------------------------------------------------------------------------------------------------------
// The connect page
// ---------------------------------------------------------------------------------------------------------------
async function pageAction(admin: SupabaseClient, action: string, body: Record<string, unknown>) {
  const sid = String(body.sid ?? "");
  const secret = String(body.secret ?? "");
  if (!UUID.test(sid) || !/^[0-9a-f]{48}$/.test(secret)) return fail(400, "invalid_input");
  const hash = await sha256Hex(secret);
  const cfg = await config(admin);
  if (action === "session") {
    const { data: s } = await admin.rpc("meta_session_get", { p_id: sid, p_hash: hash, p_claim: false });
    if (!s) return fail(404, "expired");
    if (!cfg.app_id || !cfg.es_config_id) return fail(409, "not_configured");
    const st = (s as { status: string }).status;
    return json(200, { app_id: cfg.app_id, es_config_id: cfg.es_config_id, fb_config_id: cfg.fb_config_id,
      graph_version: cfg.graph_version, clinic: (s as { clinic?: string }).clinic ?? "", status: st });
  }
  const code = String(body.code ?? "");
  if (code.length < 10 || code.length > 2000 || /\s/.test(code)) return fail(400, "invalid_input");
  // One atomic claim: pending -> working, so a double click cannot run twice (L2).
  const { data: s } = await admin.rpc("meta_session_claim", { p_id: sid, p_hash: hash });
  const sess = s as { org_id: string; member_id: string } | null;
  if (!sess) return fail(409, "already_used");
  const found = await discover(cfg, code,
    ID.test(String(body.waba_id ?? "")) ? String(body.waba_id) : null,
    ID.test(String(body.phone_number_id ?? "")) ? String(body.phone_number_id) : null);
  if (!found.ok) {
    await admin.rpc("meta_session_finish", { p_id: sid, p_ok: false, p_result: found, p_error: String(found.code) });
    return json(409, found);
  }
  // Held until the owner confirms the names in the app; the page alone can never attach anything (H2).
  const summary = summarize(found.assets as Assets);
  const { error } = await admin.rpc("meta_session_hold", { p_id: sid, p_assets: found.assets, p_summary: summary });
  if (error) return fail(409, "expired");
  return json(200, { ok: true, confirm_in_app: true, summary });
}

/** The names the owner checks in the app before anything is attached (no tokens). */
function summarize(a: Assets): Record<string, unknown> {
  const wa = a.whatsapp as Record<string, unknown> | undefined;
  const page = a.page as Record<string, unknown> | undefined;
  const ig = a.instagram as Record<string, unknown> | undefined;
  return {
    business: a.business_name ?? null,
    whatsapp: wa ? { display_phone: wa.display_phone ?? null, verified_name: wa.verified_name ?? null } : null,
    page: page ? { name: page.name ?? null, id: page.id } : null,
    instagram: ig ? { username: ig.username ?? null } : null,
  };
}

type Assets = Record<string, unknown>;

/** Code -> token -> the assets the user granted (read only: nothing is subscribed or saved here). */
async function discover(cfg: Cfg, code: string, wabaHint: string | null, phoneHint: string | null):
  Promise<{ ok: boolean; code?: string; detail?: string; assets?: Assets }> {
  if (!cfg.app_id || !cfg.app_secret) return { ok: false, code: "not_configured" };
  const tok = await graph(cfg, `oauth/access_token?${new URLSearchParams({
    client_id: cfg.app_id, client_secret: cfg.app_secret, code,
  })}`, null);
  let token = String(tok.payload.access_token ?? "");
  if (!tok.ok || token.length < 20) return { ok: false, code: "code_refused", detail: graphCode(tok.payload) };
  // A long-lived token where Meta gives one (system-user tokens are already long-lived; failures are ignored).
  const long = await graph(cfg, `oauth/access_token?${new URLSearchParams({
    grant_type: "fb_exchange_token", client_id: cfg.app_id, client_secret: cfg.app_secret, fb_exchange_token: token,
  })}`, null);
  if (long.ok && typeof long.payload.access_token === "string") token = long.payload.access_token;

  const dbg = await graph(cfg, `debug_token?input_token=${encodeURIComponent(token)}`, `${cfg.app_id}|${cfg.app_secret}`);
  const d = (dbg.payload.data ?? {}) as { user_id?: string; scopes?: string[]; expires_at?: number;
    granular_scopes?: { scope: string; target_ids?: string[] }[] };
  const scopes = Array.isArray(d.scopes) ? d.scopes : [];
  const targets = (scope: string) => (d.granular_scopes ?? []).find((g) => g.scope === scope)?.target_ids ?? [];
  const assets: Assets = {
    user_id: d.user_id ?? null, scopes, user_token: token,
    token_expires_at: d.expires_at && d.expires_at > 0 ? new Date(d.expires_at * 1000).toISOString() : null,
  };

  // WhatsApp
  const waba = wabaHint ?? targets("whatsapp_business_management")[0] ?? null;
  if (waba && ID.test(waba)) {
    const nums = await graph(cfg, `${waba}/phone_numbers?fields=id,display_phone_number,verified_name,quality_rating`, token);
    const list = (nums.payload.data ?? []) as { id: string; display_phone_number?: string; verified_name?: string }[];
    const num = list.find((n) => n.id === phoneHint) ?? (list.length === 1 ? list[0] : undefined);
    if (num && ID.test(num.id)) {
      const biz = await graph(cfg, `${waba}?fields=owner_business_info`, token);
      const owner = biz.payload.owner_business_info as { id?: string; name?: string } | undefined;
      assets.business_id = owner?.id ?? null;
      assets.business_name = owner?.name ?? null;
      assets.whatsapp = { waba_id: waba, phone_number_id: num.id, display_phone: num.display_phone_number ?? null,
        verified_name: num.verified_name ?? null, token };
    }
  }

  // Facebook Page + Instagram: only a Page the user granted (L3); with no granular list, only a single Page.
  const pages = await graph(cfg, "me/accounts?fields=id,name,access_token,instagram_business_account{id,username}&limit=50", token);
  const plist = (pages.payload.data ?? []) as { id: string; name?: string; access_token?: string;
    instagram_business_account?: { id?: string; username?: string } }[];
  const allowedPages = targets("pages_messaging").concat(targets("pages_show_list"));
  const page = allowedPages.length > 0 ? plist.find((p) => allowedPages.includes(p.id))
    : plist.length === 1 ? plist[0] : undefined;
  if (page && ID.test(page.id) && page.access_token) {
    assets.page = { id: page.id, name: page.name ?? null, token: page.access_token };
    const ig = page.instagram_business_account;
    if (ig?.id && ID.test(ig.id)) assets.instagram = { id: ig.id, username: ig.username ?? null };
  }
  if (!assets.whatsapp && !assets.page) return { ok: false, code: "nothing_granted" };
  return { ok: true, assets };
}

/** After the owner's confirmation in the app: subscriptions, number registration, tokens to Vault for the clinic. */
async function attach(admin: SupabaseClient, cfg: Cfg, org: string, member: string, held: Assets): Promise<Record<string, unknown>> {
  const assets: Assets = { ...held };
  delete assets.user_token;
  delete assets.business_name;
  const notes: string[] = [];
  const wa = assets.whatsapp as Record<string, unknown> | undefined;
  if (wa && typeof wa.token === "string" && typeof wa.waba_id === "string" && typeof wa.phone_number_id === "string") {
    const sub = await graph(cfg, `${wa.waba_id}/subscribed_apps`, wa.token, { method: "POST" });
    const reg = await registerNumber(admin, cfg, org, wa.phone_number_id, wa.token);
    assets.whatsapp = { ...wa, subscribed: sub.ok, registered: reg };
    if (!sub.ok) notes.push("whatsapp_webhook");
  }
  const page = assets.page as Record<string, unknown> | undefined;
  if (page && typeof page.token === "string" && typeof page.id === "string") {
    const sub = await graph(cfg, `${page.id}/subscribed_apps`, page.token, {
      method: "POST", form: { subscribed_fields: PAGE_FIELDS },
    });
    assets.page = { ...page, subscribed: sub.ok };
    if (!sub.ok) notes.push("page_webhook");
  }
  const { data: saved, error } = await admin.rpc("meta_platform_save", { p_org: org, p_member: member, p_assets: assets });
  if (error) {
    const c = /asset_in_use|invalid_input|not_allowed/.exec(error.message ?? "")?.[0] ?? "save_failed";
    return { ok: false, code: c };
  }
  return { ok: true, connections: saved, notes };
}

/**
 * Registers the number for Cloud API with a two-step PIN kept in Vault (one per clinic, so a reconnect uses the same
 * PIN); "already registered" counts as done.
 */
async function registerNumber(admin: SupabaseClient, cfg: Cfg, org: string, phoneId: string, token: string): Promise<boolean> {
  const { data: pin } = await admin.rpc("meta_wa_pin", { p_connection: org });
  if (typeof pin !== "string" || !/^[0-9]{6}$/.test(pin)) return false;
  const reg = await graph(cfg, `${phoneId}/register`, token, {
    method: "POST", body: JSON.stringify({ messaging_product: "whatsapp", pin }),
  });
  if (reg.ok) return true;
  const msg = JSON.stringify(reg.payload).toLowerCase();
  return msg.includes("already") && msg.includes("regist");
}

async function unsubscribe(admin: SupabaseClient, cfg: Cfg, org: string, channels: string[]) {
  const { data } = await admin.rpc("meta_health_targets", { p_org: org });
  for (const t of (data ?? []) as Target[]) {
    if (!channels.includes(t.channel) || !t.token) continue;
    if (t.channel === "whatsapp" && t.waba_id) await graph(cfg, `${t.waba_id}/subscribed_apps`, t.token, { method: "DELETE" });
    if (t.channel === "messenger" && t.page_id) await graph(cfg, `${t.page_id}/subscribed_apps`, t.token, { method: "DELETE" });
  }
}

// ---------------------------------------------------------------------------------------------------------------
// Health
// ---------------------------------------------------------------------------------------------------------------
type Target = { connection_id: string; org_id: string; channel: string; phone_number_id: string | null;
  waba_id: string | null; page_id: string | null; ig_user_id: string | null; token: string | null };

function broken(code: string): string | null {
  if (code === "token_expired") return "token_expired";
  if (code === "permission_missing") return "permission_missing";
  if (code === "account_restricted") return "account_restricted";
  return null;
}

async function healthRun(admin: SupabaseClient, cfg: Cfg, org: string | null) {
  const { data } = await admin.rpc("meta_health_targets", { p_org: org });
  const out: Record<string, unknown>[] = [];
  for (const t of ((data ?? []) as Target[]).slice(0, 500)) {
    if (!t.token) {
      await admin.rpc("meta_health_save", { p_connection: t.connection_id, p: { broken_reason: "token_expired" } });
      out.push({ id: t.connection_id, code: "token_expired" });
      continue;
    }
    const p: Record<string, unknown> = {};
    let code = "ok";
    if (t.channel === "whatsapp" && t.phone_number_id) {
      const h = await readHealth(fetch, cfg.graph_version, t.phone_number_id, t.token);
      if ("code" in h) code = h.code;
      else {
        await admin.rpc("wa_health_save", { p_connection: t.connection_id, p_reading: h });
        p.registered = true;
      }
      if (t.waba_id && code === "ok") {
        const sub = await graph(cfg, `${t.waba_id}/subscribed_apps`, t.token);
        p.subscribed = Array.isArray(sub.payload.data) && (sub.payload.data as unknown[]).length > 0;
        if (!sub.ok) code = graphCode(sub.payload);
      }
    } else if (t.channel === "messenger" && t.page_id) {
      const info = await graph(cfg, `${t.page_id}?fields=name`, t.token);
      if (!info.ok) code = graphCode(info.payload);
      else {
        p.name = info.payload.name;
        const sub = await graph(cfg, `${t.page_id}/subscribed_apps`, t.token);
        p.subscribed = Array.isArray(sub.payload.data) && (sub.payload.data as unknown[]).length > 0;
      }
    } else if (t.channel === "instagram" && t.ig_user_id) {
      const info = await graph(cfg, `${t.ig_user_id}?fields=username`, t.token);
      if (!info.ok) code = graphCode(info.payload);
      else p.name = info.payload.username;
    }
    const b = code === "ok" ? null : broken(code);
    if (b) p.broken_reason = b;
    if (code === "ok" || b) {
      if (p.subscribed === false) p.broken_reason = p.broken_reason ?? "webhook_unsubscribed";
      await admin.rpc("meta_health_save", { p_connection: t.connection_id, p: { ...p, error: code === "ok" ? null : code } });
    }
    out.push({ id: t.connection_id, channel: t.channel, code });
  }
  return { checked: out.length, results: out };
}
