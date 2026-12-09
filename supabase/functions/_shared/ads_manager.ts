// The clinic owner's side of Meta ads (specs/029): which ad accounts the shared Meta connection can see, the softer
// connect check (spend reports need only ads_read; sending outcomes and changing ads are extras), the campaigns and
// ad sets with their status and daily budget, the two safe changes (pause / resume, daily budget) and instant-form
// leads. Everything goes through a MetaTransport (meta_ads.ts), so the Deno test runs on a fake and nothing reaches
// Meta. Rules as in meta_ads.ts: money is integer minor units; no token or payload is logged; errors are short codes.

import {
  type AccountFacts,
  classifyError,
  CURRENCY_EXPONENT,
  MetaAdsError,
  type MetaAnswer,
  type MetaTransport,
} from "./meta_ads.ts";

// deno-lint-ignore no-explicit-any
type Json = any;
const DIGITS = /^[0-9]{1,30}$/;

export const SCOPE_READ = "ads_read";
export const SCOPE_MANAGE = "ads_management";
export const SCOPE_EVENTS = "whatsapp_business_manage_events";
export const SCOPE_LEADS = "leads_retrieval";

export type TokenFacts =
  | { ok: true; scopes: string[]; expiresAt: string | null; canRead: boolean; canManage: boolean; canEvents: boolean;
    canLeads: boolean }
  | { ok: false; code: string };

/** The token's scopes and expiry (`debug_token`), or why it cannot be used. `ads_management` includes reading. */
export async function tokenFacts(t: MetaTransport): Promise<TokenFacts> {
  try {
    const dbg = await t.get("debug_token");
    if (dbg.status !== 200 || dbg.body?.error) {
      const c = classifyError(dbg);
      return { ok: false, code: c.state === "broken" && c.reason === "token_expired" ? "token_expired" : "token_revoked" };
    }
    const d = (dbg.body.data ?? {}) as Json;
    if (d.is_valid === false) return { ok: false, code: "token_revoked" };
    const scopes: string[] = Array.isArray(d.scopes) ? d.scopes.map(String) : [];
    const exp = Number(d.expires_at ?? 0);
    const canManage = scopes.includes(SCOPE_MANAGE);
    return {
      ok: true, scopes,
      expiresAt: Number.isFinite(exp) && exp > 0 ? new Date(exp * 1000).toISOString() : null,
      canRead: canManage || scopes.includes(SCOPE_READ), canManage,
      canEvents: scopes.includes(SCOPE_EVENTS) || canManage, canLeads: scopes.includes(SCOPE_LEADS),
    };
  } catch (e) {
    return { ok: false, code: e instanceof MetaAdsError ? e.code : "network" };
  }
}

/** Meta's account_status in plain codes the app has words for. */
export function accountProblem(status: number | null, currency: string): string | null {
  if (CURRENCY_EXPONENT[currency] === undefined) return "unknown_currency";
  switch (status) {
    case 1: case null: return null;
    case 2: return "account_disabled";
    case 3: return "account_unpaid";
    case 7: case 8: case 9: return "account_review";
    case 100: case 101: return "account_closed";
    default: return null;
  }
}

export type AvailableAccount = AccountFacts & { problem: string | null };
export type AccountsResult = { ok: true; accounts: AvailableAccount[] } | { ok: false; code: string };

function accountOf(a: Json): AvailableAccount | null {
  const id = String(a?.account_id ?? String(a?.id ?? "").replace(/^act_/, ""));
  if (!DIGITS.test(id)) return null;
  const currency = String(a.currency ?? "");
  const status = typeof a.account_status === "number" ? a.account_status : null;
  return {
    meta_account_id: id, name: String(a.name ?? "").slice(0, 120) || id, currency,
    timezone_name: String(a.timezone_name || "UTC").slice(0, 60), meta_status: status,
    problem: accountProblem(status, currency),
  };
}

/** Every ad account the signed-in Meta user can use (at most 300), with its currency, zone and any problem. */
export async function listAccounts(t: MetaTransport): Promise<AccountsResult> {
  const out: AvailableAccount[] = [];
  try {
    let answer = await t.get("me/adaccounts", {
      fields: "account_id,name,currency,timezone_name,account_status", limit: "100",
    });
    for (let page = 0; page < 3; page++) {
      if (answer.status !== 200 || answer.body?.error) {
        const c = classifyError(answer);
        return { ok: false, code: c.state === "broken" ? (c.reason ?? "token_revoked") : c.state === "throttled" ? "busy" : "meta_error" };
      }
      for (const a of (Array.isArray(answer.body.data) ? answer.body.data : []) as Json[]) {
        const acc = accountOf(a);
        if (acc) out.push(acc);
      }
      const next = (answer.body.paging as Json)?.next;
      if (typeof next !== "string" || !next) break;
      answer = await t.next(next);
    }
  } catch (e) {
    return { ok: false, code: e instanceof MetaAdsError ? e.code : "network" };
  }
  return { ok: true, accounts: out };
}

export type OwnerAccess =
  | { ok: true; accounts: AccountFacts[]; dataset: { id: string; name: string } | null; expiresAt: string | null;
    scopes: string[]; canManage: boolean; canEvents: boolean }
  | { ok: false; code: string };

/**
 * The owner's connect check: the token must read ads and each chosen account must answer with a currency we know.
 * The events dataset is found when it can be (the one linked to the WhatsApp account, else the account's first
 * pixel) and is otherwise left empty: spend and the report work without it, only sending outcomes waits.
 */
export async function checkOwnerAccess(t: MetaTransport, accountIds: string[], wabaId: string | null,
  keepDataset: string | null = null): Promise<OwnerAccess> {
  const tf = await tokenFacts(t);
  if (!tf.ok) return tf;
  if (!tf.canRead) return { ok: false, code: "no_ads_read" };
  try {
    const accounts: AccountFacts[] = [];
    for (const id of accountIds) {
      const a = await t.get(`act_${id}`, { fields: "account_id,name,currency,timezone_name,account_status" });
      if (a.status !== 200 || a.body?.error) return { ok: false, code: "account_not_assigned" };
      const acc = accountOf({ ...a.body, account_id: id });
      if (!acc) return { ok: false, code: "account_not_assigned" };
      if (acc.problem === "unknown_currency") return { ok: false, code: "unknown_currency" };
      const { problem: _p, ...facts } = acc;
      accounts.push(facts);
    }
    let dataset: { id: string; name: string } | null = null;
    const tryDataset = async (path: string, params?: Record<string, string>) => {
      if (dataset) return;
      try {
        const r = await t.get(path, params);
        const first = Array.isArray(r.body?.data) ? (r.body.data as Json[])[0] : r.body;
        if (r.status === 200 && first && DIGITS.test(String(first.id))) {
          dataset = { id: String(first.id), name: String(first.name ?? "").slice(0, 120) };
        }
      } catch { /* no dataset: outcomes wait, the report works */ }
    };
    if (keepDataset) await tryDataset(keepDataset, { fields: "id,name" });
    if (tf.canEvents && wabaId) await tryDataset(`${wabaId}/dataset`);
    if (tf.canEvents && accountIds.length) await tryDataset(`act_${accountIds[0]}/adspixels`, { fields: "id,name", limit: "1" });
    return { ok: true, accounts, dataset, expiresAt: tf.expiresAt, scopes: tf.scopes, canManage: tf.canManage,
      canEvents: tf.canEvents };
  } catch (e) {
    return { ok: false, code: e instanceof MetaAdsError ? e.code : "network" };
  }
}

// ------------------------------------------------------------------------------------------- structure and changes

export type AdNode = {
  level: "campaign" | "adset"; meta_id: string; parent_meta_id: string | null; name: string;
  /** What the owner set: ACTIVE or PAUSED (anything else is passed on as Meta gave it). */
  status: string;
  /** What is really happening (ACTIVE, PAUSED, CAMPAIGN_PAUSED, WITH_ISSUES, IN_PROCESS, PENDING_REVIEW and so on). */
  effective_status: string;
  /** Daily budget in the account currency's minor units; null when the budget is not a daily one at this level. */
  daily_budget_minor: number | null;
  has_lifetime_budget: boolean;
};
export type StructureResult = { ok: true; nodes: AdNode[] } | { ok: false; code: string };

/** Meta gives budgets as whole numbers of its own "cents" (offset 100; 1 for zero-decimal currencies). */
export function budgetToMinor(raw: unknown, currency: string): number | null {
  const s = String(raw ?? "");
  if (!/^[0-9]{1,15}$/.test(s) || s === "0") return null;
  const exp = CURRENCY_EXPONENT[currency];
  if (exp !== 2 && exp !== 0) return null; // 3-decimal currencies: Meta's offset differs; not changed from here
  return Number(s);
}

function nodeOf(level: "campaign" | "adset", r: Json, currency: string): AdNode | null {
  if (!r || !DIGITS.test(String(r.id))) return null;
  const parent = level === "adset" ? String(r.campaign_id ?? "") : null;
  if (level === "adset" && !DIGITS.test(parent!)) return null;
  const life = /^[0-9]{1,15}$/.test(String(r.lifetime_budget ?? "")) && String(r.lifetime_budget) !== "0";
  return {
    level, meta_id: String(r.id), parent_meta_id: parent, name: String(r.name ?? "").slice(0, 400),
    status: String(r.status ?? "").slice(0, 30), effective_status: String(r.effective_status ?? r.status ?? "").slice(0, 30),
    daily_budget_minor: budgetToMinor(r.daily_budget, currency), has_lifetime_budget: life,
  };
}

function refusalCode(answer: MetaAnswer): string {
  const c = classifyError(answer);
  if (c.state === "throttled") return "busy";
  if (c.state === "broken") return c.reason === "no_ads_read" ? "no_ads_manage" : (c.reason ?? "token_revoked");
  return c.code;
}

async function readAll(t: MetaTransport, path: string, fields: string): Promise<{ ok: true; rows: Json[] } | { ok: false; code: string }> {
  const rows: Json[] = [];
  let answer = await t.get(path, { fields, limit: "200" });
  for (let page = 0; page < 5; page++) {
    if (answer.status !== 200 || answer.body?.error) return { ok: false, code: refusalCode(answer) };
    for (const r of (Array.isArray(answer.body.data) ? answer.body.data : []) as Json[]) rows.push(r);
    const next = (answer.body.paging as Json)?.next;
    if (typeof next !== "string" || !next) break;
    answer = await t.next(next);
  }
  return { ok: true, rows };
}

/** The account's campaigns and ad sets as they are at Meta right now (two reads; archived and deleted are left out). */
export async function readStructure(t: MetaTransport, accountId: string, currency: string): Promise<StructureResult> {
  try {
    const c = await readAll(t, `act_${accountId}/campaigns`, "id,name,status,effective_status,daily_budget,lifetime_budget");
    if (!c.ok) return c;
    const s = await readAll(t, `act_${accountId}/adsets`, "id,name,status,effective_status,daily_budget,lifetime_budget,campaign_id");
    if (!s.ok) return s;
    const nodes: AdNode[] = [];
    for (const r of c.rows) {
      const n = nodeOf("campaign", r, currency);
      if (n) nodes.push(n);
    }
    for (const r of s.rows) {
      const n = nodeOf("adset", r, currency);
      if (n) nodes.push(n);
    }
    return { ok: true, nodes };
  } catch (e) {
    return { ok: false, code: e instanceof MetaAdsError ? e.code : "network" };
  }
}

export type ChangeResult = { ok: true } | { ok: false; code: string };

/** Pause or resume one campaign, ad set or ad. Nothing else about it changes. */
export async function setStatus(t: MetaTransport, metaId: string, on: boolean): Promise<ChangeResult> {
  if (!DIGITS.test(metaId)) return { ok: false, code: "invalid_input" };
  try {
    const r = await t.post(metaId, { status: on ? "ACTIVE" : "PAUSED" });
    if (r.status !== 200 || r.body?.error || r.body?.success === false) return { ok: false, code: refusalCode(r) };
    return { ok: true };
  } catch (e) {
    return { ok: false, code: e instanceof MetaAdsError ? e.code : "network" };
  }
}

/** The most a daily budget may grow in one step from inside the app; more is done in Ads Manager on purpose. */
export const BUDGET_MAX_FACTOR = 3;

/**
 * Whether a new daily budget is a change the app makes: there is a daily budget now, the new one is positive, is not
 * the same, and is at most 3 times the current one. Otherwise a code the screen answers with a link to Ads Manager.
 */
export function budgetCheck(currentMinor: number | null, newMinor: number, currency: string): string | null {
  const exp = CURRENCY_EXPONENT[currency];
  if (exp !== 2 && exp !== 0) return "budget_currency";
  if (currentMinor === null) return "no_daily_budget";
  if (!Number.isSafeInteger(newMinor) || newMinor <= 0) return "invalid_input";
  if (newMinor === currentMinor) return "same_budget";
  if (newMinor > currentMinor * BUDGET_MAX_FACTOR) return "budget_too_big";
  return null;
}

export type BudgetNow = { ok: true; name: string; daily_budget_minor: number | null } | { ok: false; code: string };

/** The object's daily budget at Meta right now (never trusted from the screen). */
export async function readBudget(t: MetaTransport, metaId: string, currency: string): Promise<BudgetNow> {
  if (!DIGITS.test(metaId)) return { ok: false, code: "invalid_input" };
  try {
    const r = await t.get(metaId, { fields: "id,name,daily_budget,lifetime_budget" });
    if (r.status !== 200 || r.body?.error) return { ok: false, code: refusalCode(r) };
    return { ok: true, name: String(r.body.name ?? "").slice(0, 400), daily_budget_minor: budgetToMinor(r.body.daily_budget, currency) };
  } catch (e) {
    return { ok: false, code: e instanceof MetaAdsError ? e.code : "network" };
  }
}

export async function setDailyBudget(t: MetaTransport, metaId: string, minor: number): Promise<ChangeResult> {
  if (!DIGITS.test(metaId) || !Number.isSafeInteger(minor) || minor <= 0) return { ok: false, code: "invalid_input" };
  try {
    const r = await t.post(metaId, { daily_budget: String(minor) });
    if (r.status !== 200 || r.body?.error || r.body?.success === false) return { ok: false, code: refusalCode(r) };
    return { ok: true };
  } catch (e) {
    return { ok: false, code: e instanceof MetaAdsError ? e.code : "network" };
  }
}

// --------------------------------------------------------------------------------------------------- lead forms

export type LeadFacts = {
  leadgen_id: string; form_id: string | null; form_name: string | null; ad_id: string | null;
  created_time: string | null; name: string; phone: string; note: string | null;
};

const PHONE_KEY = /phone|mobile|whats|\u0647\u0627\u062a\u0641|\u0645\u0648\u0628\u0627\u064a\u0644|\u062c\u0648\u0627\u0644|\u0631\u0642\u0645/i;
const NAME_KEY = /name|\u0627\u0633\u0645|\u0627\u0644\u0627\u0633\u0645/i;
const PHONE_VALUE = /^[+0-9\u0660-\u0669][0-9\u0660-\u0669 ()-]{6,20}$/;

/** One lead as Meta gives it (`field_data`) in our shape: the name, the phone, and the other answers as a note. */
export function leadFacts(raw: Json, formName: string | null = null): LeadFacts | null {
  if (!raw || !/^[0-9]{1,40}$/.test(String(raw.id))) return null;
  const fields = (Array.isArray(raw.field_data) ? raw.field_data : []) as Json[];
  let phone = "";
  let full = "";
  let first = "";
  let last = "";
  const rest: string[] = [];
  for (const f of fields) {
    const key = String(f?.name ?? "");
    const value = String(Array.isArray(f?.values) ? f.values[0] ?? "" : "").trim();
    if (!value) continue;
    if (!phone && PHONE_VALUE.test(value) && (PHONE_KEY.test(key) || !NAME_KEY.test(key))) phone = value;
    else if (key === "first_name") first = value;
    else if (key === "last_name") last = value;
    else if (!full && NAME_KEY.test(key)) full = value;
    else if (key !== "email") rest.push(`${key}: ${value}`);
  }
  const name = (full || `${first} ${last}`).trim().slice(0, 80);
  return {
    leadgen_id: String(raw.id),
    form_id: /^[0-9]{1,40}$/.test(String(raw.form_id)) ? String(raw.form_id) : null,
    form_name: formName ? formName.slice(0, 200) : null,
    ad_id: DIGITS.test(String(raw.ad_id)) ? String(raw.ad_id) : null,
    created_time: typeof raw.created_time === "string" ? raw.created_time : null,
    name, phone, note: rest.length ? rest.join(" | ").slice(0, 500) : null,
  };
}

const LEAD_FIELDS = "id,created_time,ad_id,form_id,field_data";

/** One lead by its id (the webhook names only the id). */
export async function readLead(t: MetaTransport, leadgenId: string): Promise<LeadFacts | null> {
  if (!/^[0-9]{1,40}$/.test(leadgenId)) return null;
  try {
    const r = await t.get(leadgenId, { fields: LEAD_FIELDS });
    if (r.status !== 200 || r.body?.error) return null;
    return leadFacts(r.body);
  } catch {
    return null;
  }
}

export type LeadPoll = { ok: true; leads: LeadFacts[]; forms: number } | { ok: false; code: string };

/**
 * The Page's instant-form leads made after [sinceUnix] (at most 10 active forms, 300 leads): a cheap catch-up for
 * leads a webhook missed. [t] must carry a token that may read the Page's leads.
 */
export async function pollLeads(t: MetaTransport, pageId: string, sinceUnix: number): Promise<LeadPoll> {
  if (!DIGITS.test(pageId)) return { ok: false, code: "invalid_input" };
  try {
    const forms = await t.get(`${pageId}/leadgen_forms`, { fields: "id,name,status", limit: "50" });
    if (forms.status !== 200 || forms.body?.error) return { ok: false, code: refusalCode(forms) === "no_ads_manage" ? "no_leads_permission" : refusalCode(forms) };
    const active = ((Array.isArray(forms.body.data) ? forms.body.data : []) as Json[])
      .filter((f) => /^[0-9]{1,40}$/.test(String(f?.id)) && String(f?.status ?? "ACTIVE") === "ACTIVE").slice(0, 10);
    const leads: LeadFacts[] = [];
    for (const f of active) {
      const r = await t.get(`${f.id}/leads`, {
        fields: LEAD_FIELDS, limit: "100",
        filtering: JSON.stringify([{ field: "time_created", operator: "GREATER_THAN", value: Math.max(0, Math.floor(sinceUnix)) }]),
      });
      if (r.status !== 200 || r.body?.error) continue;
      for (const raw of (Array.isArray(r.body.data) ? r.body.data : []) as Json[]) {
        const l = leadFacts({ ...raw, form_id: raw.form_id ?? f.id }, String(f.name ?? "") || null);
        if (l && leads.length < 300) leads.push(l);
      }
    }
    return { ok: true, leads, forms: active.length };
  } catch (e) {
    return { ok: false, code: e instanceof MetaAdsError ? e.code : "network" };
  }
}

/** The Page's own token (leads are read with it), or null when the user token may not manage the Page. */
export async function pageToken(t: MetaTransport, pageId: string): Promise<string | null> {
  if (!DIGITS.test(pageId)) return null;
  try {
    const r = await t.get(pageId, { fields: "access_token" });
    const tok = typeof r.body?.access_token === "string" ? r.body.access_token : "";
    return r.status === 200 && tok.length >= 20 ? tok : null;
  } catch {
    return null;
  }
}
