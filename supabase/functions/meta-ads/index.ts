// meta-ads: station 6 of the growth engine (specs/018 server contract "Edge Function meta-ads"). Deployed with
// verify_jwt = false: it checks every caller itself.
//
// Entry 1, the jobs: header x-engine-secret (engine_secret_ok, read with the service role; _engine_call sends no
// Authorization header). Body { "action": "pull" } from growth_nightly / growth_tick: pulls every due range of every
// connected ad account until none is left or 110 s. { "action": "send" } from growth_tick (outcomes waiting, at most
// every 10 minutes): claims, sends and records outcomes until none is left or 110 s (research R14-R17).
// { "action": "nightly" } from growth_nightly (specs/023 US3), the night's ONE Edge call: pull -> send (the day's
// outcomes) -> spend_reconcile -> wa_health through _shared/nightly.ts, each step on its own within one budget; the
// answer reports every step. growth_tick no longer wakes `send`; `pull` and `send` stay for the hourly pull retry
// and by hand.
//
// Entry 2, the admin console: a platform admin's session (is_platform_admin). Actions: connect, connect_sample,
// set_variant, go_live, reconnect, disconnect, status (platform_ads_clinic; without org_id platform_ads_list),
// set_test, set_sending, pull_now, set_rate, outcomes (platform_ads_outcomes), and the platform-wide event_map /
// set_event_map (no org_id). Every action writes
// platform_audit with the admin's id; no token or test code is ever written there, logged or answered.
// Errors are { "code": ... } only.
//
// Entry 3, the clinic owner (specs/029): a clinic member's session whose role holds reports.money_ads (a platform
// admin may act for support). Actions my_* in ./clinic.ts: my_overview, my_accounts, my_connect, my_disconnect,
// my_structure, my_set_status, my_set_budget, my_sync, my_leads_sync. The token is the one the shared Meta connection
// handed over (ads_adopt_meta_token); it never leaves the server. Jobs entry also takes { action: "lead" } (one
// instant-form lead from the Page webhook) and { action: "leads" } (the catch-up poll).
import { createClient } from "npm:@supabase/supabase-js@2";
import { type NightStep, runNightly } from "../_shared/nightly.ts";
import { type NightDb, spendReconcile, waHealth } from "../_shared/wa_nightly.ts";
import {
  cachedSampleLoader,
  checkAccess,
  liveTransport,
  MetaAdsError,
  rateToPpm,
  type SampleLoader,
  runPulls,
  runSends,
  SAMPLE_ACCOUNT_ID,
  SAMPLE_VARIANTS,
  SAMPLE_WABA_ID,
  sampleTransport,
} from "../_shared/meta_ads.ts";
import { clinicEntry, leadFromWebhook, runLeadPolls } from "./clinic.ts";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DIGITS = /^[0-9]{1,30}$/;
const OUTCOME_STATES = new Set(["waiting", "claimed", "sent", "accepted", "refused", "skipped", "too_late"]);
const GRAPH_VERSION = Deno.env.get("GRAPH_VERSION") ?? undefined;
/** The contract's 120 seconds, less a margin for the last Meta call and the answer. */
const BUDGET_MS = 110_000;
/**
 * The night's one call (specs/023): the whole run and each step's cap. Pull first (spend for the report), then the
 * day's outcomes, then the WhatsApp side; what does not fit waits for the next night (and the hourly pull retry).
 */
const NIGHT_BUDGET_MS = 130_000;
const NIGHT_CAPS = { pull: 50_000, send: 40_000, spend_reconcile: 20_000, wa_health: 25_000, leads: 15_000 } as const;
/** "Pull now" and the first pull after a connect answer the console sooner. */
const CONSOLE_BUDGET_MS = 90_000;

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-synapse-version, x-synapse-platform, x-synapse-source",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { ...CORS, "content-type": "application/json" } });
const fail = (status: number, code: string) => json(status, { code });

type Admin = ReturnType<typeof createClient>;
type Body = Record<string, unknown>;

// Codes the database may raise, passed on to the console as they are.
const KNOWN = new Set([
  "invalid_input", "not_found", "account_in_other_clinic", "sample_mode", "live_clinic", "not_sample", "not_live",
  "too_many_accounts", "no_test_code", "same_currency", "busy", "invalid_rows",
]);

/**
 * The sample account's recorded files for this invocation: read through the server-only ads_sample_file RPC
 * (public.ad_sample_files) with the service-role client, each file at most once. They are not bundled with the
 * function. The client is made per request, so the cache lives as long as one invocation.
 */
const sampleLoaders = new WeakMap<Admin, SampleLoader>();
function sampleFiles(admin: Admin): SampleLoader {
  let l = sampleLoaders.get(admin);
  if (!l) {
    l = cachedSampleLoader(async (name) => {
      const { data, error } = await admin.rpc("ads_sample_file", { p_name: name });
      if (error || data == null) throw new MetaAdsError("sample_missing");
      return data;
    });
    sampleLoaders.set(admin, l);
  }
  return l;
}

/** Background work after the answer (the first pull after a connect), where the runtime offers it. */
function later(p: Promise<unknown>) {
  // deno-lint-ignore no-explicit-any
  const rt = (globalThis as any).EdgeRuntime;
  if (rt?.waitUntil) rt.waitUntil(p.catch(() => {}));
  else p.catch(() => {});
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  try {
    if (req.method !== "POST") return fail(405, "method_not_allowed");
    const url = Deno.env.get("SUPABASE_URL")!;
    const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    let body: Body = {};
    try {
      body = await req.json();
    } catch {
      body = {};
    }

    // Entry 1: the jobs.
    const secret = req.headers.get("x-engine-secret");
    if (secret !== null) {
      if (secret.length < 32) return fail(401, "not_allowed");
      const { data: okSecret } = await admin.rpc("engine_secret_ok", { p_secret: secret });
      if (okSecret !== true) return fail(401, "not_allowed");
      if (body.action === "pull") {
        return json(200, await runPulls(admin, {
          budgetMs: BUDGET_MS, graphVersion: GRAPH_VERSION, sampleFiles: sampleFiles(admin),
        }));
      }
      if (body.action === "send") {
        return json(200, await runSends(admin, {
          budgetMs: BUDGET_MS, graphVersion: GRAPH_VERSION, sampleFiles: sampleFiles(admin),
        }));
      }
      if (body.action === "nightly") {
        return json(200, await runNightly(nightSteps(admin), { budgetMs: NIGHT_BUDGET_MS }));
      }
      // specs/029: one instant-form lead named by the Page's webhook, and the catch-up poll of every clinic's forms.
      if (body.action === "lead") {
        return json(200, await leadFromWebhook(admin, body, GRAPH_VERSION));
      }
      if (body.action === "leads") {
        return json(200, await runLeadPolls(admin, { budgetMs: 60_000, graphVersion: GRAPH_VERSION }));
      }
      return fail(400, "invalid_input");
    }

    // Entry 2: the admin console.
    const caller = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: userData, error: userError } = await caller.auth.getUser();
    if (userError || !userData.user) return fail(401, "not_allowed");
    // Entry 3 (specs/029): the clinic owner (reports.money_ads), every action named my_*.
    if (typeof body.action === "string" && body.action.startsWith("my_")) {
      const r = await clinicEntry({
        admin, caller, userId: userData.user.id, body, graphVersion: GRAPH_VERSION, sampleFiles: sampleFiles(admin),
        later,
      });
      return json(r.status, r.body);
    }
    const { data: isAdmin } = await caller.rpc("is_platform_admin");
    if (isAdmin !== true) return fail(403, "not_allowed");
    const adminId = userData.user.id;

    // Platform-wide: the Meta name of each outcome (research R12; console Platform ? Ads events).
    if (body.action === "event_map") {
      const { data } = await admin.from("platform_settings").select("value").eq("key", "ads_event_map").maybeSingle();
      return json(200, { map: data?.value ?? null });
    }
    if (body.action === "set_event_map") {
      const map = body.map;
      if (!map || typeof map !== "object" || Array.isArray(map)) return fail(400, "invalid_input");
      const r = await call(admin, "ads_set_event_map", { p_map: map }, "map");
      if (r.ok) await log(admin, adminId, "ads_event_map_set", null, { map });
      return r;
    }

    // Every clinic's connection, figures and alerts (console home page, specs/018 US5).
    if (body.action === "status" && body.org_id == null) {
      return await call(admin, "platform_ads_list", {}, "clinics");
    }

    const org = body.org_id;
    if (typeof org !== "string" || !UUID.test(org)) return fail(400, "invalid_input");

    switch (body.action) {
      case "status":
        return await call(admin, "platform_ads_clinic", { p_org: org }, "status");
      case "connect":
        return await connect(admin, adminId, org, body);
      case "reconnect":
        return await reconnect(admin, adminId, org, body);
      case "connect_sample":
        return await connectSample(admin, adminId, org, body);
      case "set_variant": {
        const variant = String(body.variant ?? "");
        if (!(SAMPLE_VARIANTS as readonly string[]).includes(variant)) return fail(400, "invalid_input");
        const r = await call(admin, "ads_set_variant", { p_org: org, p_variant: variant }, "ok");
        if (r.ok) await log(admin, adminId, "ads_mode_changed", org, { mode: "sample", variant });
        return r;
      }
      case "go_live": {
        const r = await call(admin, "ads_go_live", { p_org: org }, "removed");
        if (r.ok) await log(admin, adminId, "ads_mode_changed", org, { mode: "off", from: "sample" });
        return r;
      }
      case "disconnect": {
        const account = body.ad_account_id == null ? null : accountId(body.ad_account_id);
        if (body.ad_account_id != null && account === null) return fail(400, "invalid_input");
        const r = await call(admin, "ads_disconnect", { p_org: org, p_account: account }, "result");
        if (r.ok) await log(admin, adminId, "ads_disconnected", org, { account: account ?? "all" });
        return r;
      }
      case "set_test": {
        const code = typeof body.test_event_code === "string" ? body.test_event_code.trim() : "";
        const on = body.on === true;
        // The code goes straight to Vault (write-only); the audit row only says whether one was given.
        const r = await call(admin, "ads_set_test", { p_org: org, p_on: on, p_code: code || null }, "ok");
        if (r.ok) await log(admin, adminId, "ads_test_mode", org, { on, code_given: code !== "" });
        return r;
      }
      case "set_sending": {
        const on = body.on === true;
        const r = await call(admin, "ads_set_sending", { p_org: org, p_on: on }, "ok");
        if (r.ok) await log(admin, adminId, "ads_sending_set", org, { on });
        return r;
      }
      case "pull_now":
        return await pullNow(admin, adminId, org);
      case "set_rate":
        return await setRate(admin, adminId, org, body);
      case "outcomes": {
        const limit = Number.isInteger(body.limit) ? Math.min(Math.max(Number(body.limit), 1), 50) : 10;
        const state = body.state == null ? "refused" : String(body.state);
        if (!OUTCOME_STATES.has(state)) return fail(400, "invalid_input");
        return await call(admin, "platform_ads_outcomes", { p_org: org, p_state: state, p_limit: limit }, "outcomes");
      }
      default:
        return fail(400, "invalid_input");
    }
  } catch (_) {
    return fail(500, "server_error");
  }
});

/** The night's steps in order (specs/023 US3); the logic of each lives in _shared. */
function nightSteps(admin: Admin): NightStep[] {
  const files = sampleFiles(admin);
  const db = admin as unknown as NightDb;
  return [
    { name: "pull", capMs: NIGHT_CAPS.pull,
      run: (budgetMs) => runPulls(admin, { budgetMs, graphVersion: GRAPH_VERSION, sampleFiles: files }) },
    { name: "send", capMs: NIGHT_CAPS.send,
      run: (budgetMs) => runSends(admin, { budgetMs, graphVersion: GRAPH_VERSION, sampleFiles: files }) },
    { name: "spend_reconcile", capMs: NIGHT_CAPS.spend_reconcile,
      run: (budgetMs) => spendReconcile(db, { budgetMs, graphVersion: GRAPH_VERSION }) },
    { name: "wa_health", capMs: NIGHT_CAPS.wa_health,
      run: (budgetMs) => waHealth(db, { budgetMs, graphVersion: GRAPH_VERSION }) },
    // specs/029: instant-form leads a webhook missed (last, so it never takes time from the steps above).
    { name: "leads", capMs: NIGHT_CAPS.leads,
      run: (budgetMs) => runLeadPolls(admin, { budgetMs, graphVersion: GRAPH_VERSION }) },
  ];
}

async function log(admin: Admin, adminId: string, action: string, orgId: string | null,
  detail: Record<string, unknown>) {
  await admin.from("platform_audit").insert({ admin_id: adminId, action, org_id: orgId, detail });
}

/** A database function with the service role; its refusal code comes back as { code }. */
async function call(admin: Admin, fn: string, args: Record<string, unknown>, key: string) {
  const { data, error } = await admin.rpc(fn, args);
  if (error) {
    const code = /^[a-z_]+/.exec(error.message ?? "")?.[0] ?? "server_error";
    return fail(code === "not_found" ? 404 : 400, KNOWN.has(code) ? code : "server_error");
  }
  return json(200, { [key]: data ?? true });
}

/** "act_123" or "123" -> "123"; anything else -> null. */
function accountId(v: unknown): string | null {
  const s = typeof v === "string" ? v.trim().replace(/^act_/, "") : "";
  return DIGITS.test(s) ? s : null;
}

function optionalDigits(v: unknown): string | null | false {
  if (v == null || v === "") return null;
  const s = String(v).trim();
  return DIGITS.test(s) ? s : false;
}

async function wabaOf(admin: Admin, org: string): Promise<string | null> {
  const { data } = await admin.rpc("ads_token_for", { p_org: org });
  const row = Array.isArray(data) ? data[0] : null;
  return row?.waba_id ? String(row.waba_id) : null;
}

// connect: the check of research R8 / R11 with the given token, then ads_connect (token to Vault), then the first
// pull in the background. Answers the accounts' names, currencies and zones and the dataset.
async function connect(admin: Admin, adminId: string, org: string, body: Body) {
  const raw = Array.isArray(body.ad_account_ids) ? body.ad_account_ids : [];
  const ids = raw.map(accountId);
  if (ids.length < 1 || ids.length > 5 || ids.some((x) => x === null) || new Set(ids).size !== ids.length) {
    return fail(400, "invalid_input");
  }
  const dataset = optionalDigits(body.dataset_id);
  const page = optionalDigits(body.page_id);
  const token = typeof body.token === "string" ? body.token.trim() : "";
  if (dataset === false || page === false || token.length < 20 || /\s/.test(token)) return fail(400, "invalid_input");
  const access = await checkAccess(liveTransport(token, GRAPH_VERSION), ids as string[], dataset, await wabaOf(admin, org));
  if (!access.ok) return fail(400, access.code);
  const expires = access.expiresAt ?? (typeof body.token_expires_at === "string" && body.token_expires_at
    ? new Date(body.token_expires_at).toISOString() : null);
  const { error } = await admin.rpc("ads_connect", {
    p_org: org, p_accounts: access.accounts, p_dataset: access.dataset?.id ?? null,
    p_dataset_name: access.dataset?.name ?? null, p_page: page, p_token: token, p_expires: expires,
  });
  if (error) {
    const code = /^[a-z_]+/.exec(error.message ?? "")?.[0] ?? "server_error";
    return fail(400, KNOWN.has(code) ? code : "server_error");
  }
  await log(admin, adminId, "ads_connected", org, {
    accounts: ids, dataset: access.dataset?.id ?? null, page: page ?? null, expires,
  });
  later(runPulls(admin, {
    org, adminId, budgetMs: CONSOLE_BUDGET_MS, graphVersion: GRAPH_VERSION, sampleFiles: sampleFiles(admin),
  }));
  return json(200, { accounts: access.accounts, dataset: access.dataset, token_expires_at: expires });
}

// reconnect: the same check on the clinic's connected accounts and dataset with a new token; only the token changes.
async function reconnect(admin: Admin, adminId: string, org: string, body: Body) {
  const token = typeof body.token === "string" ? body.token.trim() : "";
  if (token.length < 20 || /\s/.test(token)) return fail(400, "invalid_input");
  const { data: status } = await admin.rpc("ads_status", { p_org: org });
  // deno-lint-ignore no-explicit-any
  const st = status as any;
  if (st?.settings?.mode !== "live") return fail(400, "not_live");
  const ids = ((st.accounts ?? []) as { meta_account_id: string; state: string }[])
    .filter((a) => a.state === "connected").map((a) => a.meta_account_id);
  if (!ids.length) return fail(400, "not_found");
  const access = await checkAccess(liveTransport(token, GRAPH_VERSION), ids, st.settings.dataset_id ?? null,
    await wabaOf(admin, org));
  if (!access.ok) return fail(400, access.code);
  const expires = access.expiresAt ?? (typeof body.token_expires_at === "string" && body.token_expires_at
    ? new Date(body.token_expires_at).toISOString() : null);
  const r = await call(admin, "ads_set_token", { p_org: org, p_token: token, p_expires: expires }, "ok");
  if (r.ok) {
    await log(admin, adminId, "ads_connected", org, { reconnect: true, expires });
    // The missing days come back with the next pull (a gap range, research R4).
    later(runPulls(admin, {
      org, adminId, budgetMs: CONSOLE_BUDGET_MS, graphVersion: GRAPH_VERSION, sampleFiles: sampleFiles(admin),
    }));
  }
  return r;
}

// connect_sample: the recorded account through the same check, then its first pull in the background.
async function connectSample(admin: Admin, adminId: string, org: string, body: Body) {
  const variant = body.variant == null ? "base" : String(body.variant);
  if (!(SAMPLE_VARIANTS as readonly string[]).includes(variant)) return fail(400, "invalid_input");
  const sample = sampleTransport("base", sampleFiles(admin));
  const access = await checkAccess(sample, [SAMPLE_ACCOUNT_ID], null, SAMPLE_WABA_ID);
  if (!access.ok) return fail(500, "server_error");
  const r = await call(admin, "ads_connect_sample", {
    p_org: org, p_variant: variant, p_accounts: access.accounts, p_dataset: access.dataset?.id ?? null,
    p_dataset_name: access.dataset?.name ?? null,
  }, "result");
  if (r.ok) {
    await log(admin, adminId, "ads_mode_changed", org, { mode: "sample", variant });
    later(runPulls(admin, { org, adminId, budgetMs: CONSOLE_BUDGET_MS, sampleFiles: sampleFiles(admin) }));
  }
  return r.ok ? json(200, { accounts: access.accounts, dataset: access.dataset, variant }) : r;
}

// pull_now: 4 an hour per clinic (FR-013); the 28 days again, or the next piece of a first pull.
async function pullNow(admin: Admin, adminId: string, org: string) {
  const { data: left, error } = await admin.rpc("ads_pull_now_allowed", { p_org: org });
  if (error) return fail(500, "server_error");
  if (typeof left !== "number" || left <= 0) return fail(429, "pull_now_limit");
  await log(admin, adminId, "ads_pull_now", org, {});
  const totals = await runPulls(admin, {
    org, force: true, adminId, budgetMs: CONSOLE_BUDGET_MS, graphVersion: GRAPH_VERSION,
    sampleFiles: sampleFiles(admin),
  });
  return json(200, { ...totals, left: left - 1 });
}

// set_rate: "1 <from> = <rate> <clinic currency>" for a month, kept as rate_ppm (research R21).
async function setRate(admin: Admin, adminId: string, org: string, body: Body) {
  const month = typeof body.month === "string" ? body.month.trim() : "";
  const from = typeof body.from_currency === "string" ? body.from_currency.trim().toUpperCase() : "";
  const rate = typeof body.rate === "string" ? body.rate.trim() : "";
  const note = typeof body.note === "string" && body.note.trim() ? body.note.trim().slice(0, 200) : null;
  if (!/^[0-9]{4}-(0[1-9]|1[0-2])$/.test(month) || !/^[A-Z]{3}$/.test(from)) return fail(400, "invalid_input");
  const { data: o } = await admin.from("organizations").select("currency").eq("id", org).maybeSingle();
  const to = o?.currency ? String(o.currency) : "";
  if (!to) return fail(404, "not_found");
  if (from === to) return fail(400, "same_currency");
  let ppm: number;
  try {
    ppm = rateToPpm(rate, from, to);
  } catch (e) {
    return fail(400, e instanceof MetaAdsError && e.code === "unknown_currency" ? "unknown_currency" : "invalid_rate");
  }
  const r = await call(admin, "ads_set_rate", {
    p_org: org, p_month: `${month}-01`, p_from: from, p_rate_ppm: ppm, p_note: note, p_admin: adminId,
  }, "id");
  if (r.ok) await log(admin, adminId, "ads_rate_set", org, { month, from, to, rate, rate_ppm: ppm });
  return r;
}
