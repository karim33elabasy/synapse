// Meta ads for the growth engine's station 6 (specs/018 research R1-R21): one code path, two transports.
// `liveTransport` talks to the Graph API with the clinic's token; `sampleTransport` answers from the recorded sample
// account (fixtures/meta_ads_sample), so a sample clinic, the Deno test and the live account share every line but the
// transport. Used by the meta-ads Edge Function only. The recorded files are not bundled with the function: the sample
// transport reads them through an injected loader (the Edge Function: the server-only `ads_sample_file` RPC over
// public.ad_sample_files; the Deno test: the JSON files on disk).
// Rules: money is integer minor units, parsed from Meta's decimal strings without a float (constitution III, R2);
// no token, phone, click id or Meta payload is ever logged or put in an error; errors are short codes.

import { healthWordIn } from "./health_terms.ts";

export const DEFAULT_GRAPH_VERSION = "v26.0";
const GRAPH_HOST = "https://graph.facebook.com/";

/** The sample account's ids (fixtures/meta_ads_sample): its ad account, the WhatsApp account its dataset hangs on. */
export const SAMPLE_ACCOUNT_ID = "000000000000001";
export const SAMPLE_WABA_ID = "000000000000008";
export const SAMPLE_VARIANTS = ["base", "day8_corrected", "broken_token", "throttled"] as const;
export type SampleVariant = typeof SAMPLE_VARIANTS[number];
/** The recorded files the sample transport reads (fixtures/meta_ads_sample; on the server public.ad_sample_files). */
export const SAMPLE_FILES = [
  "account.json", "ads_removed.json", "dataset.json", "debug_token.json", "debug_token_broken.json", "events_ok.json",
  "insights_base_p1.json", "insights_base_p2.json", "insights_base_p3.json", "insights_day8_corrected_p1.json",
  "insights_day8_corrected_p2.json", "insights_day8_corrected_p3.json", "insights_throttled.json",
] as const;
export type SampleFile = typeof SAMPLE_FILES[number];
/** Answers one recorded file's parsed JSON; throws when it cannot. */
// deno-lint-ignore no-explicit-any
export type SampleLoader = (name: SampleFile) => Promise<any>;

/** [load] with each file read at most once (one per invocation in the Edge Function). */
export function cachedSampleLoader(load: SampleLoader): SampleLoader {
  // deno-lint-ignore no-explicit-any
  const seen = new Map<SampleFile, Promise<any>>();
  return (name) => {
    let p = seen.get(name);
    if (!p) {
      p = load(name);
      p.catch(() => seen.delete(name)); // a failed read is tried again on the next ask
      seen.set(name, p);
    }
    return p;
  };
}

/** Insights of research R1: one request (with pages) gives every ad ? day with its ad set and campaign. */
export const INSIGHTS_FIELDS =
  "account_currency,campaign_id,campaign_name,adset_id,adset_name,ad_id,ad_name,spend,impressions,clicks,actions," +
  "date_start,date_stop";
/** Meta's count of conversations started (research R7); absent -> null. */
export const CONVERSATIONS_ACTION = "onsite_conversion.messaging_conversation_started_7d";
/** The scopes a clinic's token needs (research R8). */
export const NEEDED_SCOPES = { ads: "ads_read", events: "whatsapp_business_manage_events" } as const;
/** Stop reading when Meta reports this share of the hourly limit used (research R6). */
export const THROTTLE_PCT = 75;
const MAX_PAGES = 200;
const TIMEOUT_MS = 30_000;

/** ISO 4217 exponents of the currencies a clinic's ad account may use (research R2). */
export const CURRENCY_EXPONENT: Readonly<Record<string, number>> = {
  EGP: 2, USD: 2, SAR: 2, AED: 2, QAR: 2, EUR: 2, GBP: 2, KWD: 3, BHD: 3, OMR: 3, JPY: 0,
};

/** A short code; never carries a token or a payload. */
export class MetaAdsError extends Error {
  readonly code: string;
  constructor(code: string) {
    super(code);
    this.code = code;
    this.name = "MetaAdsError";
  }
}

export type MetaAnswer = { status: number; body: Record<string, unknown>; headers: Record<string, string> };

/** The seam between the reader / checker and Meta (research R20). */
export interface MetaTransport {
  readonly kind: "live" | "sample";
  /** GET /{path}?{params}. `debug_token` checks the transport's own token. */
  get(path: string, params?: Record<string, string>): Promise<MetaAnswer>;
  /** GET of a `paging.next` address Meta gave. */
  next(url: string): Promise<MetaAnswer>;
  /** POST /{path} with a JSON body. */
  post(path: string, body: Record<string, unknown>): Promise<MetaAnswer>;
}

type FetchFn = (input: string, init?: RequestInit) => Promise<Response>;

const THROTTLE_HEADERS = ["x-fb-ads-insights-throttle", "x-business-use-case-usage"];

/** The Graph API with the clinic's token in the Authorization header (never in a URL we build or log). */
export function liveTransport(token: string, graphVersion?: string, fetchFn: FetchFn = fetch): MetaTransport {
  const version = /^v[0-9]{2}\.[0-9]$/.test(graphVersion ?? "") ? graphVersion! : DEFAULT_GRAPH_VERSION;
  const base = `${GRAPH_HOST}${version}/`;
  async function call(url: string, init: RequestInit): Promise<MetaAnswer> {
    let res: Response;
    try {
      res = await fetchFn(url, {
        ...init,
        headers: { ...(init.headers ?? {}), Authorization: `Bearer ${token}` },
        signal: AbortSignal.timeout(TIMEOUT_MS),
      });
    } catch {
      throw new MetaAdsError("network");
    }
    const body = await res.json().catch(() => ({})) as Record<string, unknown>;
    const headers: Record<string, string> = {};
    for (const h of THROTTLE_HEADERS) {
      const v = res.headers.get(h);
      if (v) headers[h] = v;
    }
    return { status: res.status, body: body && typeof body === "object" ? body : {}, headers };
  }
  return {
    kind: "live",
    get(path, params = {}) {
      const q = new URLSearchParams(path === "debug_token" ? { ...params, input_token: token } : params);
      return call(`${base}${path}?${q}`, { method: "GET" });
    },
    next(url) {
      if (!url.startsWith(GRAPH_HOST)) throw new MetaAdsError("bad_next");
      return call(url, { method: "GET" });
    },
    post(path, body) {
      return call(`${base}${path}`, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify(body),
      });
    },
  };
}

// deno-lint-ignore no-explicit-any
type Json = any;
const ok = (body: Json, headers: Record<string, string> = {}): MetaAnswer => ({ status: 200, body, headers });
const refused = (body: Json, headers: Record<string, string> = {}): MetaAnswer => ({ status: 400, body, headers });
const unknownObject = () =>
  refused({ error: { message: "Unsupported get request.", type: "GraphMethodException", code: 100, error_subcode: 33 } });

const PAGES: ReadonlySet<string> = new Set<SampleFile>([
  "insights_base_p1.json", "insights_base_p2.json", "insights_base_p3.json",
  "insights_day8_corrected_p1.json", "insights_day8_corrected_p2.json", "insights_day8_corrected_p3.json",
]);

/**
 * The recorded sample account (research R20). It never calls Meta; the variant drives the US2 and US5 tests. [load]
 * gives the recorded files (see SampleLoader); a file it cannot give fails the call as a network error would.
 */
export function sampleTransport(variant: SampleVariant | string, load: SampleLoader): MetaTransport {
  const v = (SAMPLE_VARIANTS as readonly string[]).includes(variant) ? variant : "base";
  let range: { since: string; until: string } | null = null;

  async function file(name: SampleFile): Promise<Json> {
    try {
      return await load(name);
    } catch {
      throw new MetaAdsError("network");
    }
  }

  // Meta returns only the rows of the asked range; the sample does the same.
  async function page(name: string): Promise<MetaAnswer> {
    if (!PAGES.has(name)) return refused({ error: { message: "Unknown page", code: 100 } });
    const p = await file(name as SampleFile);
    const data = (p.data as Json[]).filter((r) =>
      !range || (String(r.date_start) >= range.since && String(r.date_start) <= range.until)
    );
    return ok({ ...p, data });
  }

  async function throttledAnswer(): Promise<MetaAnswer> {
    const { _headers, ...body } = await file("insights_throttled.json");
    return refused(body, _headers ?? {});
  }

  return {
    kind: "sample",
    async get(path, params = {}) {
      if (path === "debug_token") {
        return v === "broken_token"
          ? refused(await file("debug_token_broken.json"))
          : ok(await file("debug_token.json"));
      }
      let m = /^act_([0-9]+)$/.exec(path);
      if (m) return m[1] === SAMPLE_ACCOUNT_ID ? ok(await file("account.json")) : unknownObject();
      m = /^act_([0-9]+)\/insights$/.exec(path);
      if (m) {
        if (m[1] !== SAMPLE_ACCOUNT_ID) return unknownObject();
        if (v === "broken_token") return refused(await file("debug_token_broken.json"));
        if (v === "throttled") return await throttledAnswer();
        try {
          const tr = JSON.parse(params.time_range ?? "null");
          range = tr && typeof tr.since === "string" && typeof tr.until === "string" ? tr : null;
        } catch {
          range = null;
        }
        return await page(v === "day8_corrected" ? "insights_day8_corrected_p1.json" : "insights_base_p1.json");
      }
      m = /^act_([0-9]+)\/ads$/.exec(path);
      if (m) return m[1] === SAMPLE_ACCOUNT_ID ? ok(await file("ads_removed.json")) : unknownObject();
      m = /^([0-9]+)\/dataset$/.exec(path);
      if (m) return m[1] === SAMPLE_WABA_ID ? ok(await file("dataset.json")) : ok({ data: [] });
      m = /^([0-9]+)$/.exec(path);
      if (m) {
        const ds = (await file("dataset.json")).data[0];
        return m[1] === ds.id ? ok({ id: ds.id, name: ds.name }) : unknownObject();
      }
      return unknownObject();
    },
    async next(url) {
      const m = /^sample:\/\/([a-z0-9_]+\.json)$/.exec(url);
      return m ? await page(m[1]) : refused({ error: { message: "Unknown page", code: 100 } });
    },
    async post(path, body) {
      // Outcomes of a sample clinic never reach Meta (FR-007, FR-036): the recorded answers stand in. The broken and
      // throttled variants answer as the pull does, so the console's walk (quickstart Q19) covers the sender too.
      if (/^[0-9]+\/events$/.test(path)) {
        if (v === "broken_token") return refused(await file("debug_token_broken.json"));
        if (v === "throttled") return await throttledAnswer();
        const n = Array.isArray(body.data) ? body.data.length : 0;
        return ok({ ...(await file("events_ok.json")), events_received: n });
      }
      return unknownObject();
    },
  };
}

// ---------------------------------------------------------------------------------------------- money (R2, R21)

/** A non-negative decimal string scaled by 10^[scale] to an integer, rounded half away from zero, without floats. */
export function scaleDecimal(value: string, scale: number): bigint {
  const s = String(value ?? "").trim();
  const m = /^([0-9]+)(?:\.([0-9]+))?$/.exec(s);
  if (!m || scale < 0 || scale > 18) throw new MetaAdsError("bad_amount");
  const frac = m[2] ?? "";
  const kept = (frac + "0".repeat(scale)).slice(0, scale);
  let n = BigInt(m[1] + kept);
  const rest = frac.slice(scale);
  if (rest.length && rest.charCodeAt(0) >= 53 /* "5" */) n += 1n;
  return n;
}

/** Meta's `spend` (a decimal string in the account's currency) in integer minor units (research R2). */
export function parseSpend(value: string, currency: string): number {
  const exp = CURRENCY_EXPONENT[currency];
  if (exp === undefined) throw new MetaAdsError("unknown_currency");
  const n = scaleDecimal(value, exp);
  if (n > BigInt(Number.MAX_SAFE_INTEGER)) throw new MetaAdsError("bad_amount");
  return Number(n);
}

/** The console's rate ("1 USD = 50.10 EGP") as minor units of [to] per minor unit of [from] ? 10^6 (research R21). */
export function rateToPpm(rate: string, from: string, to: string): number {
  const ef = CURRENCY_EXPONENT[from];
  const et = CURRENCY_EXPONENT[to];
  if (ef === undefined || et === undefined) throw new MetaAdsError("unknown_currency");
  const n = scaleDecimal(rate, 6 + et - ef);
  if (n <= 0n || n > 9_000_000_000_000n) throw new MetaAdsError("bad_amount");
  return Number(n);
}

// ------------------------------------------------------------------------------------------ errors (R6, R8)

export type BrokenReason = "token_expired" | "token_revoked" | "no_ads_read" | "account_not_assigned";
export type Classified = { state: "throttled" | "failed" | "broken"; code: string; reason?: BrokenReason };

const isThrottleCode = (c: number) => c === 4 || c === 17 || c === 613 || (c >= 80000 && c <= 80014);

/** Meta's refusal as a run state: throttled (retry next hour), broken (the token or a permission), or failed. */
export function classifyError(answer: MetaAnswer): Classified {
  const e = (answer.body?.error ?? {}) as { code?: unknown; error_subcode?: unknown };
  const code = typeof e.code === "number" ? e.code : null;
  const sub = typeof e.error_subcode === "number" ? e.error_subcode : null;
  if (code === null) return { state: "failed", code: `http_${answer.status}` };
  const tag = `meta_${code}`;
  if (isThrottleCode(code)) return { state: "throttled", code: tag };
  if (code === 190) {
    return { state: "broken", code: tag, reason: sub === 463 || sub === 467 ? "token_expired" : "token_revoked" };
  }
  if (code === 102) return { state: "broken", code: tag, reason: "token_expired" };
  if (code === 10 || code === 200 || code === 294) return { state: "broken", code: tag, reason: "no_ads_read" };
  if (code === 100 && sub === 33) return { state: "broken", code: tag, reason: "account_not_assigned" };
  return { state: "failed", code: tag };
}

/** The highest share of the hourly Insights limit Meta reports in its headers, or 0. */
export function throttlePct(headers: Record<string, string>): number {
  let pct = 0;
  const raw = headers["x-fb-ads-insights-throttle"];
  if (raw) {
    try {
      const j = JSON.parse(raw) as Record<string, unknown>;
      for (const k of ["app_id_util_pct", "acc_id_util_pct"]) {
        const v = Number(j[k]);
        if (Number.isFinite(v)) pct = Math.max(pct, v);
      }
    } catch { /* an unreadable header counts as 0 */ }
  }
  return pct;
}

// ----------------------------------------------------------------------------------------------- reading (R1)

export type SpendRow = {
  campaign_id: string; campaign_name: string; adset_id: string; adset_name: string; ad_id: string; ad_name: string;
  day: string; spend_minor: number; impressions: number; clicks: number; meta_conversations: number | null;
};
export type ReadResult =
  | { ok: true; rows: SpendRow[]; pages: number }
  | { ok: false; state: "throttled" | "failed" | "broken"; code: string; reason?: BrokenReason; pages: number };

const DIGITS = /^[0-9]{1,30}$/;
const DAY = /^[0-9]{4}-[0-9]{2}-[0-9]{2}$/;
const count = (v: unknown) => {
  const n = Number(v ?? 0);
  return Number.isSafeInteger(n) && n >= 0 ? n : 0;
};

/** One Insights row in our shape; `null` when Meta's row is not usable. */
export function toSpendRow(r: Json, currency: string): SpendRow | null {
  if (!r || !DIGITS.test(String(r.ad_id)) || !DIGITS.test(String(r.adset_id)) || !DIGITS.test(String(r.campaign_id)) ||
    !DAY.test(String(r.date_start))) return null;
  if (r.account_currency && r.account_currency !== currency) throw new MetaAdsError("currency_changed");
  let conv: number | null = null;
  if (Array.isArray(r.actions)) {
    const a = r.actions.find((x: Json) => x?.action_type === CONVERSATIONS_ACTION);
    if (a) conv = count(a.value);
  }
  return {
    campaign_id: String(r.campaign_id), campaign_name: String(r.campaign_name ?? "").slice(0, 400),
    adset_id: String(r.adset_id), adset_name: String(r.adset_name ?? "").slice(0, 400),
    ad_id: String(r.ad_id), ad_name: String(r.ad_name ?? "").slice(0, 400),
    day: String(r.date_start), spend_minor: parseSpend(String(r.spend ?? "0"), currency),
    impressions: count(r.impressions), clicks: count(r.clicks), meta_conversations: conv,
  };
}

/** Every ad ? day of [from]...[to] for one ad account, all pages, or why not (research R1, R5, R6). */
export async function readInsights(t: MetaTransport, accountId: string, from: string, to: string, currency: string):
  Promise<ReadResult> {
  const rows: SpendRow[] = [];
  let pages = 0;
  try {
    let answer = await t.get(`act_${accountId}/insights`, {
      level: "ad",
      time_increment: "1",
      time_range: JSON.stringify({ since: from, until: to }),
      fields: INSIGHTS_FIELDS,
      limit: "500",
    });
    while (true) {
      if (answer.status !== 200 || answer.body?.error) {
        const c = classifyError(answer);
        return { ok: false, state: c.state, code: c.code, reason: c.reason, pages };
      }
      pages++;
      const data = Array.isArray(answer.body.data) ? answer.body.data : [];
      for (const r of data) {
        const row = toSpendRow(r, currency);
        if (row && row.day >= from && row.day <= to) rows.push(row);
      }
      const next = (answer.body.paging as Json)?.next;
      if (typeof next !== "string" || !next) break;
      if (throttlePct(answer.headers) >= THROTTLE_PCT) return { ok: false, state: "throttled", code: "throttle_75", pages };
      if (pages >= MAX_PAGES) return { ok: false, state: "failed", code: "too_many_pages", pages };
      answer = await t.next(next);
    }
  } catch (e) {
    return { ok: false, state: "failed", code: e instanceof MetaAdsError ? e.code : "unknown", pages };
  }
  return { ok: true, rows, pages };
}

/** The account's ads Meta reports deleted or archived (for "removed at Meta"); empty when Meta does not answer. */
export async function removedAds(t: MetaTransport, accountId: string): Promise<string[]> {
  const ids: string[] = [];
  try {
    let answer = await t.get(`act_${accountId}/ads`, {
      fields: "id,effective_status",
      filtering: JSON.stringify([{ field: "effective_status", operator: "IN", value: ["DELETED", "ARCHIVED"] }]),
      limit: "500",
    });
    for (let i = 0; i < 10; i++) {
      if (answer.status !== 200 || !Array.isArray(answer.body?.data)) break;
      for (const a of answer.body.data as Json[]) if (DIGITS.test(String(a?.id))) ids.push(String(a.id));
      const next = (answer.body.paging as Json)?.next;
      if (typeof next !== "string" || !next) break;
      answer = await t.next(next);
    }
  } catch { /* the ads stay as they are until the next pull */ }
  return ids;
}

// --------------------------------------------------------------------------------------- the access check (R8, R11)

export type AccountFacts = {
  meta_account_id: string; name: string; currency: string; timezone_name: string; meta_status: number | null;
};
export type AccessResult =
  | { ok: true; accounts: AccountFacts[]; dataset: { id: string; name: string } | null; expiresAt: string | null }
  | { ok: false; code: string };

/**
 * The connect check (research R8, R11): the token's scopes (`debug_token`), each ad account, and the events dataset
 * (the one given, else the one linked to the WhatsApp account). Answers the first missing thing as a code:
 * token_expired, token_revoked, no_ads_read, no_events_permission, account_not_assigned, unknown_currency,
 * dataset_not_found, no_whatsapp, network.
 */
export async function checkAccess(t: MetaTransport, accountIds: string[], datasetId: string | null,
  wabaId: string | null): Promise<AccessResult> {
  try {
    const dbg = await t.get("debug_token");
    if (dbg.status !== 200 || dbg.body?.error) {
      const c = classifyError(dbg);
      return { ok: false, code: c.reason === "token_expired" ? "token_expired" : "token_revoked" };
    }
    const d = (dbg.body.data ?? {}) as Json;
    if (d.is_valid === false) return { ok: false, code: "token_revoked" };
    const scopes: string[] = Array.isArray(d.scopes) ? d.scopes.map(String) : [];
    if (!scopes.includes(NEEDED_SCOPES.ads)) return { ok: false, code: "no_ads_read" };
    if (!scopes.includes(NEEDED_SCOPES.events)) return { ok: false, code: "no_events_permission" };
    const exp = Number(d.expires_at ?? 0);
    const expiresAt = Number.isFinite(exp) && exp > 0 ? new Date(exp * 1000).toISOString() : null;

    const accounts: AccountFacts[] = [];
    for (const id of accountIds) {
      const a = await t.get(`act_${id}`, {
        fields: "name,currency,timezone_name,timezone_offset_hours_utc,account_status",
      });
      if (a.status !== 200 || a.body?.error) return { ok: false, code: "account_not_assigned" };
      const currency = String(a.body.currency ?? "");
      if (CURRENCY_EXPONENT[currency] === undefined) return { ok: false, code: "unknown_currency" };
      accounts.push({
        meta_account_id: id,
        name: String(a.body.name ?? "").slice(0, 120),
        currency,
        timezone_name: String(a.body.timezone_name || "UTC").slice(0, 60),
        meta_status: typeof a.body.account_status === "number" ? a.body.account_status : null,
      });
    }

    let ds: { id: string; name: string } | null = null;
    if (datasetId) {
      const r = await t.get(datasetId, { fields: "id,name" });
      if (r.status !== 200 || r.body?.error || String(r.body.id ?? "") !== datasetId) {
        return { ok: false, code: "dataset_not_found" };
      }
      ds = { id: datasetId, name: String(r.body.name ?? "").slice(0, 120) };
    } else {
      if (!wabaId) return { ok: false, code: "no_whatsapp" };
      // A GET only: creating a dataset is the owner's choice (research R11).
      const r = await t.get(`${wabaId}/dataset`);
      const first = Array.isArray(r.body?.data) ? (r.body.data as Json[])[0] : null;
      if (r.status !== 200 || !first || !DIGITS.test(String(first.id))) return { ok: false, code: "dataset_not_found" };
      ds = { id: String(first.id), name: String(first.name ?? "").slice(0, 120) };
    }
    return { ok: true, accounts, dataset: ds, expiresAt };
  } catch (e) {
    return { ok: false, code: e instanceof MetaAdsError ? e.code : "network" };
  }
}

// ------------------------------------------------------------------------------------------------ the pull (R4)

/** The database calls the pull needs (a SupabaseClient fits; the Deno test passes a fake). */
export type Rpc = { rpc(fn: string, args?: Record<string, unknown>): PromiseLike<{ data: unknown; error: unknown }> };
export type PullTarget = {
  org_id: string; account_id: string; meta_account_id: string; kind: string; from_day: string; to_day: string;
  mode: "live" | "sample"; sample_variant: string; currency: string; is_sample: boolean;
};
export type PullTotals = { done: number; throttled: number; failed: number; broken: number; rows: number };

/**
 * Pulls every due range (ads_pull_targets) until none is left or [budgetMs]: one account at a time, sequential pages.
 * Each range is saved in one transaction (ads_pull_save) or ended throttled / failed; a refused token marks the
 * clinic broken. An account that did not end `done` is not tried again in the same call.
 */
export async function runPulls(db: Rpc, opts: {
  org?: string | null; force?: boolean; adminId?: string | null; budgetMs: number; graphVersion?: string;
  transportFor?: (t: PullTarget, token: string | null) => MetaTransport;
  /** The recorded files for a sample clinic (see SampleLoader). */
  sampleFiles: SampleLoader;
}): Promise<PullTotals> {
  const totals: PullTotals = { done: 0, throttled: 0, failed: 0, broken: 0, rows: 0 };
  const deadline = Date.now() + opts.budgetMs;
  const tokens = new Map<string, string | null>();
  const stopped = new Set<string>();
  const seen = new Set<string>();
  let force = opts.force === true;

  async function tokenOf(org: string): Promise<string | null> {
    if (!tokens.has(org)) {
      const { data } = await db.rpc("ads_token_for", { p_org: org });
      const row = Array.isArray(data) ? data[0] : null;
      tokens.set(org, row?.token ? String(row.token) : null);
    }
    return tokens.get(org) ?? null;
  }

  async function end(run: string, state: "throttled" | "failed", code: string, pages = 0) {
    await db.rpc("ads_pull_end", { p_run: run, p_state: state, p_code: code, p_pages: pages });
  }

  async function pullOne(t: PullTarget): Promise<"done" | "throttled" | "failed" | "broken"> {
    const { data: run, error: startError } = await db.rpc("ads_pull_start", {
      p_account: t.account_id, p_kind: t.kind, p_from: t.from_day, p_to: t.to_day, p_admin: opts.adminId ?? null,
    });
    if (startError || typeof run !== "string") return "failed";
    try {
      const token = t.mode === "sample" ? null : await tokenOf(t.org_id);
      if (t.mode !== "sample" && !token) {
        await end(run, "failed", "no_token");
        await db.rpc("ads_mark_broken", { p_org: t.org_id, p_reason: "token_revoked" });
        return "broken";
      }
      const transport = opts.transportFor
        ? opts.transportFor(t, token)
        : t.mode === "sample"
        ? sampleTransport(t.sample_variant, opts.sampleFiles)
        : liveTransport(token!, opts.graphVersion);
      const read = await readInsights(transport, t.meta_account_id, t.from_day, t.to_day, t.currency);
      if (!read.ok) {
        await end(run, read.state === "throttled" ? "throttled" : "failed", read.code, read.pages);
        if (read.state === "broken" && read.reason) {
          await db.rpc("ads_mark_broken", { p_org: t.org_id, p_reason: read.reason });
        }
        return read.state;
      }
      const removed = await removedAds(transport, t.meta_account_id);
      const { data: saved, error } = await db.rpc("ads_pull_save", {
        p_run: run, p_rows: read.rows, p_removed: removed, p_pages: read.pages,
      });
      if (error || (saved as Json)?.result !== "done") {
        await end(run, "failed", "save_failed", read.pages);
        return "failed";
      }
      totals.rows += read.rows.length;
      return "done";
    } catch {
      await end(run, "failed", "unknown");
      return "failed";
    }
  }

  for (let round = 0; round < 100 && Date.now() < deadline; round++) {
    const { data, error } = await db.rpc("ads_pull_targets", { p_org: opts.org ?? null, p_force: force });
    force = false;
    if (error) break;
    const targets = ((Array.isArray(data) ? data : []) as PullTarget[])
      .filter((t) => !stopped.has(t.account_id) && !seen.has(`${t.account_id}:${t.from_day}:${t.to_day}`));
    if (!targets.length) break;
    for (const t of targets) {
      if (Date.now() >= deadline) break;
      seen.add(`${t.account_id}:${t.from_day}:${t.to_day}`);
      const result = await pullOne(t);
      totals[result]++;
      if (result !== "done") stopped.add(t.account_id);
    }
  }
  return totals;
}

// ------------------------------------------------------------------------------ sending outcomes (R10, R13-R17)

/** Meta takes up to 1,000 events in one request (research R10). */
export const SEND_BATCH = 1000;
/** Tries of one request on a passing failure (network, 5xx, throttling), with these waits in between. */
export const SEND_BACKOFF_MS = [1_000, 4_000] as const;

/** The only keys an event may carry (FR-030): nothing else ever leaves, whatever the database built. */
const EVENT_KEYS = ["event_name", "event_time", "event_id", "action_source", "messaging_channel", "user_data",
  "custom_data", "event_source_url"] as const;
const USER_KEYS = ["whatsapp_business_account_id", "ctwa_clid", "page_id", "ph"] as const;
/** Offline events (specs/023: walk-ins, phone bookings): hashed phone, hashed person id, hashed country; nothing else. */
const STORE_USER_KEYS = ["ph", "external_id", "country"] as const;
/**
 * Website events (specs/024 FR-043-FR-045: a clinic page's generic `Contact`): hashed phone, person id and country,
 * and Meta's click cookie value `fbc`; the event carries the site's origin only (never a page path) and no custom_data.
 */
const WEB_USER_KEYS = ["ph", "external_id", "country", "fbc"] as const;
const ORIGIN_URL = /^https:\/\/[a-z0-9.-]{3,120}\/$/;
const FBC = /^fb\.1\.\d{10,13}\.[\x21-\x7e]{1,400}$/;
const HEX64 = /^[0-9a-f]{64}$/;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/**
 * Meta's customer-information rule for a phone (research R15): digits only with the country code, no "+", no
 * leading zeros, then SHA-256 as lowercase hex. The database hashes the same way; this one is the sender's guard.
 */
export async function hashPhone(phone: string): Promise<string | null> {
  const digits = String(phone ?? "").replace(/[^0-9]/g, "").replace(/^0+/, "");
  if (!digits) return null;
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(digits));
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

/** SHA-256 of a text as lowercase hex (external_id and country of an offline event, specs/023). */
export async function sha256Hex(text: string): Promise<string> {
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

/**
 * The event as Meta may receive it: only the allowed keys, value and currency only in `custom_data`, every customer
 * field a SHA-256 hash (a plain value is hashed here, never sent). Business messaging (018) carries the WhatsApp
 * account, the click id, the page and `ph`; an offline event (`action_source` physical_store, specs/023) carries only
 * `ph`, `external_id` and `country`, and no `messaging_channel`. Null when the event lacks its name, id or time.
 */
export async function cleanEvent(ev: Json): Promise<Record<string, unknown> | null> {
  if (!ev || typeof ev !== "object") return null;
  if (typeof ev.event_name !== "string" || !/^[A-Za-z]{2,40}$/.test(ev.event_name)) return null;
  if (typeof ev.event_id !== "string" || !UUID.test(ev.event_id)) return null;
  if (typeof ev.event_time !== "number" || !Number.isSafeInteger(ev.event_time) || ev.event_time <= 0) return null;
  const store = ev.action_source === "physical_store";
  const web = ev.action_source === "website";
  const out: Record<string, unknown> = {};
  for (const k of EVENT_KEYS) if (ev[k] !== undefined && ev[k] !== null) out[k] = ev[k];
  if (!web) delete out.event_source_url;
  if (web) {
    // specs/024: only a page's generic event; the origin is checked, a health word anywhere drops the event.
    if (typeof ev.event_source_url !== "string" || !ORIGIN_URL.test(ev.event_source_url)) return null;
    out.action_source = "website";
    delete out.messaging_channel;
    delete out.custom_data;
  } else if (store) {
    out.action_source = "physical_store";
    delete out.messaging_channel;
  } else {
    out.action_source = "business_messaging";
    out.messaging_channel = "whatsapp";
  }
  const user: Record<string, unknown> = {};
  const u = (ev.user_data ?? {}) as Json;
  for (const k of web ? WEB_USER_KEYS : store ? STORE_USER_KEYS : USER_KEYS) {
    const val = u[k];
    if (val === undefined || val === null || val === "") continue;
    if (k === "fbc") {
      if (FBC.test(String(val))) user[k] = String(val);
    } else if (k === "ph" || k === "external_id" || k === "country") {
      const list: string[] = [];
      for (const p of Array.isArray(val) ? val : [val]) {
        const s = String(p).trim().toLowerCase();
        if (!s) continue;
        const h = HEX64.test(s) ? s : k === "ph" ? await hashPhone(s) : await sha256Hex(s);
        if (h) list.push(h);
      }
      if (list.length) user[k] = list;
    } else if (/^[\x21-\x7e]{1,500}$/.test(String(val))) {
      user[k] = String(val);
    }
  }
  out.user_data = user;
  delete out.custom_data;
  const c = (ev.custom_data ?? null) as Json;
  if (!web && c && typeof c === "object" && /^[A-Z]{3}$/.test(String(c.currency)) && typeof c.value === "number" &&
    Number.isFinite(c.value) && c.value >= 0) {
    out.custom_data = { currency: String(c.currency), value: c.value };
  }
  // SC-011: no health word in what Meta reads as text (the name, the URL, custom data); hashes and click ids are opaque.
  if (healthWordIn([out.event_name, out.event_source_url ?? null, out.custom_data ?? null])) return null;
  return out;
}

export type OutcomeResult = {
  event_id: string;
  result: "accepted" | "refused" | "waiting" | "broken";
  code?: number | null;
  subcode?: number | null;
  message?: string | null;
  reason?: BrokenReason;
  answer?: Record<string, unknown>;
};

type EventsAnswer =
  | { kind: "ok"; answer: Record<string, unknown> }
  | { kind: "passing" }
  | { kind: "broken"; reason: BrokenReason }
  | { kind: "refused"; code: number | null; subcode: number | null; message: string | null; answer: Record<string, unknown> };

/** Meta's answer to POST /{dataset}/events, as the sender acts on it (research R16). Never keeps the payload. */
export function classifyEvents(answer: MetaAnswer): EventsAnswer {
  const e = (answer.body?.error ?? null) as Json;
  if (answer.status === 200 && !e) {
    const b = answer.body ?? {};
    const kept: Record<string, unknown> = {};
    if (typeof b.events_received === "number") kept.events_received = b.events_received;
    if (typeof b.fbtrace_id === "string") kept.fbtrace_id = b.fbtrace_id.slice(0, 60);
    if (Array.isArray(b.messages) && b.messages.length) {
      kept.messages = (b.messages as unknown[]).slice(0, 5).map((m) => String(m).slice(0, 200));
    }
    return { kind: "ok", answer: kept };
  }
  const code = typeof e?.code === "number" ? e.code : null;
  const sub = typeof e?.error_subcode === "number" ? e.error_subcode : null;
  if (answer.status >= 500 || code === null || code === 1 || code === 2 || e?.is_transient === true ||
    isThrottleCode(code)) return { kind: "passing" };
  const c = classifyError(answer);
  if (c.state === "broken" && (code === 190 || code === 102)) return { kind: "broken", reason: c.reason! };
  const msg = typeof e?.error_user_msg === "string" && e.error_user_msg
    ? e.error_user_msg
    : typeof e?.message === "string" ? e.message : null;
  return {
    kind: "refused", code, subcode: sub, message: msg ? msg.slice(0, 300) : null,
    answer: { code, error_subcode: sub, type: typeof e?.type === "string" ? e.type.slice(0, 60) : null,
      fbtrace_id: typeof e?.fbtrace_id === "string" ? e.fbtrace_id.slice(0, 60) : null },
  };
}

export type SendOptions = { sleep?: (ms: number) => Promise<void>; backoffMs?: readonly number[] };
const realSleep = (ms: number) => new Promise<void>((r) => setTimeout(r, ms));

/** One request (with `test_event_code` in test mode), tried again after a passing failure with backoff. */
async function postEvents(t: MetaTransport, datasetId: string, events: Record<string, unknown>[],
  testCode: string | null, opts: SendOptions): Promise<EventsAnswer> {
  const waits = opts.backoffMs ?? SEND_BACKOFF_MS;
  const sleep = opts.sleep ?? realSleep;
  const body: Record<string, unknown> = { data: events };
  if (testCode) body.test_event_code = testCode;
  for (let i = 0; ; i++) {
    let a: EventsAnswer;
    try {
      a = classifyEvents(await t.post(`${datasetId}/events`, body));
    } catch {
      a = { kind: "passing" };
    }
    if (a.kind !== "passing" || i >= waits.length) return a;
    await sleep(waits[i]);
  }
}

function resultsOf(ids: string[], a: EventsAnswer): OutcomeResult[] {
  return ids.map((event_id) => {
    switch (a.kind) {
      case "ok":
        return { event_id, result: "accepted", answer: a.answer };
      case "passing":
        return { event_id, result: "waiting" };
      case "broken":
        return { event_id, result: "broken", reason: a.reason };
      default:
        return { event_id, result: "refused", code: a.code, subcode: a.subcode, message: a.message, answer: a.answer };
    }
  });
}

/**
 * Sends up to [SEND_BATCH] events of one clinic to its dataset (research R16): one request; on a refused request
 * each event alone once, so one bad event does not hold the others; a passing failure or a broken token leaves them
 * waiting (or marks the connection broken). An event the guard drops is refused locally, never sent.
 */
export async function sendBatch(t: MetaTransport, datasetId: string, raw: Json[], testCode: string | null,
  opts: SendOptions = {}): Promise<OutcomeResult[]> {
  const out: OutcomeResult[] = [];
  const events: Record<string, unknown>[] = [];
  for (const ev of raw) {
    const c = await cleanEvent(ev);
    if (c) events.push(c);
    else if (typeof ev?.event_id === "string" && UUID.test(ev.event_id)) {
      out.push({ event_id: ev.event_id, result: "refused", code: null, subcode: null, message: "not_sendable" });
    }
  }
  if (!events.length) return out;
  if (!DIGITS.test(datasetId)) return out.concat(resultsOf(events.map((e) => String(e.event_id)), { kind: "passing" }));
  const first = await postEvents(t, datasetId, events, testCode, opts);
  if (first.kind !== "refused" || events.length === 1) {
    return out.concat(resultsOf(events.map((e) => String(e.event_id)), first));
  }
  for (const ev of events) {
    const a = await postEvents(t, datasetId, [ev], testCode, opts);
    out.push(...resultsOf([String(ev.event_id)], a));
    if (a.kind === "broken") {
      // The token itself failed: the rest wait for the reconnect instead of being tried one by one.
      const rest = events.slice(events.indexOf(ev) + 1).map((e) => String(e.event_id));
      out.push(...resultsOf(rest, a));
      break;
    }
  }
  return out;
}

export type SendTotals = { accepted: number; refused: number; waiting: number; broken: number; events: number };
type ClaimRow = { org_id: string; dataset_id: string; mode: "live" | "sample"; test_mode: boolean;
  sample_variant: string; events: Json[] };

/**
 * The sender (meta-ads `send`, research R14-R17): claims the outcomes that wait (ads_claim_outcomes builds each event
 * with the hashed phone and applies the guards and the 7-day limit), sends them per clinic in batches of up to
 * 1,000 with the test code in test mode, through the sample's answers for a sample clinic (never Meta), and saves
 * every event's answer (ads_outcome_results). Stops at [budgetMs], or after a round that left events waiting.
 */
export async function runSends(db: Rpc, opts: {
  budgetMs: number; graphVersion?: string; limit?: number;
  transportFor?: (row: ClaimRow, token: string | null) => MetaTransport;
  /** The recorded files for a sample clinic (see SampleLoader). */
  sampleFiles: SampleLoader;
} & SendOptions): Promise<SendTotals> {
  const totals: SendTotals = { accepted: 0, refused: 0, waiting: 0, broken: 0, events: 0 };
  const deadline = Date.now() + opts.budgetMs;
  const limit = Math.max(1, Math.min(opts.limit ?? 500, 1000));
  const secrets = new Map<string, { token: string | null; test_code: string | null }>();

  async function secretsOf(org: string) {
    if (!secrets.has(org)) {
      const { data } = await db.rpc("ads_token_for", { p_org: org });
      const row = Array.isArray(data) ? data[0] : null;
      secrets.set(org, { token: row?.token ? String(row.token) : null, test_code: row?.test_code ? String(row.test_code) : null });
    }
    return secrets.get(org)!;
  }

  for (let round = 0; round < 20 && Date.now() < deadline; round++) {
    const { data, error } = await db.rpc("ads_claim_outcomes", { p_limit: limit });
    if (error) break;
    const rows = (Array.isArray(data) ? data : []) as ClaimRow[];
    if (!rows.length) break;
    let claimed = 0;
    let held = false;
    for (const row of rows) {
      const events = Array.isArray(row.events) ? row.events : [];
      claimed += events.length;
      const ids = events.map((e) => String(e?.event_id ?? "")).filter((x) => UUID.test(x));
      let results: OutcomeResult[] = [];
      const s = await secretsOf(row.org_id);
      const testCode = row.test_mode ? s.test_code : null;
      let transport: MetaTransport | null = null;
      if (row.mode === "sample") {
        transport = opts.transportFor
          ? opts.transportFor(row, null)
          : sampleTransport(row.sample_variant, opts.sampleFiles);
      } else if (!s.token) {
        results = ids.map((event_id) => ({ event_id, result: "broken" as const, reason: "token_revoked" as const }));
      } else if (row.test_mode && !testCode) {
        results = ids.map((event_id) => ({ event_id, result: "waiting" as const })); // never a test outcome live
      } else {
        transport = opts.transportFor ? opts.transportFor(row, s.token) : liveTransport(s.token, opts.graphVersion);
      }
      if (transport) {
        for (let i = 0; i < events.length; i += SEND_BATCH) {
          const chunk = events.slice(i, i + SEND_BATCH);
          if (Date.now() >= deadline) {
            results.push(...chunk.map((e) => ({ event_id: String(e?.event_id ?? ""), result: "waiting" as const })));
            continue;
          }
          results.push(...await sendBatch(transport, String(row.dataset_id ?? ""), chunk, testCode, opts));
        }
      }
      results = results.filter((r) => UUID.test(r.event_id));
      await db.rpc("ads_outcome_results", { p_results: results.map((r) => ({ org_id: row.org_id, ...r })) });
      for (const r of results) {
        totals[r.result]++;
        if (r.result === "waiting" || r.result === "broken") held = true;
      }
      totals.events += events.length;
    }
    if (held || claimed < limit) break;
  }
  return totals;
}
