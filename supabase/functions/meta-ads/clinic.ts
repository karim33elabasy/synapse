// meta-ads, entry 3 (specs/029): the clinic owner's own actions on the clinic's Meta ads, and instant-form leads.
// The caller is a clinic member whose role holds reports.money_ads (checked with the caller's own session; a platform
// admin may act for support). The Meta token is the one the shared Meta connection handed over
// (ads_adopt_meta_token): it is read from Vault per request and never answered, logged or put in an error.
// A sample clinic never reaches Meta: its changes are recorded as `sample` and answered as such.
// Answers are { status, body }; a refusal is { code } only.
import {
  budgetCheck,
  checkOwnerAccess,
  type LeadFacts,
  listAccounts,
  pageToken,
  pollLeads,
  readBudget,
  readLead,
  readStructure,
  setDailyBudget,
  setStatus,
  tokenFacts,
} from "../_shared/ads_manager.ts";
import { liveTransport, runPulls, type SampleLoader } from "../_shared/meta_ads.ts";

// deno-lint-ignore no-explicit-any
type Db = any;
type Body = Record<string, unknown>;
export type Answer = { status: number; body: Record<string, unknown> };

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DIGITS = /^[0-9]{1,30}$/;
const ok = (body: Record<string, unknown>): Answer => ({ status: 200, body });
const no = (status: number, code: string, extra: Record<string, unknown> = {}): Answer =>
  ({ status, body: { code, ...extra } });
/** Database refusals passed on as they are. */
const KNOWN = new Set(["invalid_input", "not_found", "account_in_other_clinic", "sample_mode", "too_many_accounts"]);
const dbCode = (error: { message?: string } | null) => {
  const code = /^[a-z_]+/.exec(error?.message ?? "")?.[0] ?? "server_error";
  return KNOWN.has(code) ? code : "server_error";
};
const accountId = (v: unknown): string | null => {
  const s = typeof v === "string" ? v.trim().replace(/^act_/, "") : "";
  return DIGITS.test(s) ? s : null;
};

type Conn = { token: string | null; waba_id: string | null; dataset_id: string | null; page_id: string | null;
  mode: string };

async function connOf(admin: Db, org: string): Promise<Conn | null> {
  const { data } = await admin.rpc("ads_token_for", { p_org: org });
  const row = Array.isArray(data) ? data[0] : null;
  if (!row) return null;
  return {
    token: row.token ? String(row.token) : null, waba_id: row.waba_id ? String(row.waba_id) : null,
    dataset_id: row.dataset_id ? String(row.dataset_id) : null, page_id: row.page_id ? String(row.page_id) : null,
    mode: String(row.mode ?? "off"),
  };
}

type Account = { id: string; meta_account_id: string; currency: string };
async function connectedAccounts(admin: Db, org: string): Promise<Account[]> {
  const { data } = await admin.from("ad_accounts").select("id, meta_account_id, currency")
    .eq("org_id", org).eq("state", "connected").order("connected_at");
  return (Array.isArray(data) ? data : []) as Account[];
}

async function audit(admin: Db, org: string, userId: string, action: string, diff: Record<string, unknown>) {
  try {
    const { data: m } = await admin.from("members").select("id").eq("org_id", org).eq("user_id", userId)
      .eq("is_active", true).limit(1);
    const { data: s } = await admin.from("ad_settings").select("id").eq("org_id", org).limit(1);
    await admin.from("audit_log").insert({
      id: crypto.randomUUID(), org_id: org, actor_member_id: m?.[0]?.id ?? null, entity: "ad_settings",
      entity_id: s?.[0]?.id ?? null, action, diff, at: new Date().toISOString(),
    });
  } catch { /* the change itself stands; the audit row is best effort */ }
}

export async function clinicEntry(ctx: {
  admin: Db; caller: Db; userId: string; body: Body; graphVersion?: string; sampleFiles: SampleLoader;
  later: (p: Promise<unknown>) => void;
}): Promise<Answer> {
  const { admin, caller, userId, body, graphVersion } = ctx;
  const org = body.org_id;
  if (typeof org !== "string" || !UUID.test(org)) return no(400, "invalid_input");
  const { data: may } = await caller.rpc("has_permission", { p_org_id: org, p_key: "reports.money_ads" });
  if (may !== true) {
    const { data: isAdmin } = await caller.rpc("is_platform_admin");
    if (isAdmin !== true) return no(403, "not_allowed");
  }
  const conn = await connOf(admin, org);
  if (!conn) return no(404, "not_found");
  const sample = conn.mode === "sample";
  const live = () => liveTransport(conn.token!, graphVersion);

  switch (body.action) {
    case "my_overview": {
      const [{ data: connection }, { data: actions }, { data: left }, { data: speed }] = await Promise.all([
        admin.rpc("ads_connected_accounts", { p_org: org }),
        admin.rpc("ads_actions_recent", { p_org: org, p_limit: 20 }),
        admin.rpc("ads_actions_left", { p_org: org }),
        admin.rpc("ads_lead_speed", { p_org: org }),
      ]);
      return ok({ connection: connection ?? null, actions: actions ?? [], actions_left: left ?? 0, lead_speed: speed ?? null });
    }

    case "my_accounts": {
      if (sample) return no(400, "sample_mode");
      if (!conn.token) return no(400, "no_meta_connection");
      const t = live();
      const tf = await tokenFacts(t);
      if (!tf.ok) return no(400, tf.code);
      await admin.from("ad_settings").update({ token_scopes: tf.scopes.join(",").slice(0, 600) }).eq("org_id", org);
      if (!tf.canRead) return no(400, "no_ads_read");
      const list = await listAccounts(t);
      if (!list.ok) return no(400, list.code);
      const ids = list.accounts.map((a) => a.meta_account_id);
      const { data: rows } = ids.length
        ? await admin.from("ad_accounts").select("meta_account_id, org_id").eq("state", "connected").in("meta_account_id", ids)
        : { data: [] };
      const mine = new Set<string>();
      const taken = new Set<string>();
      for (const r of (rows ?? []) as { meta_account_id: string; org_id: string }[]) {
        (r.org_id === org ? mine : taken).add(r.meta_account_id);
      }
      return ok({
        accounts: list.accounts.map((a) => ({
          ...a, connected: mine.has(a.meta_account_id),
          problem: taken.has(a.meta_account_id) ? "account_in_other_clinic" : a.problem,
        })),
        can_manage: tf.canManage, can_events: tf.canEvents, can_leads: tf.canLeads,
      });
    }

    case "my_connect": {
      if (sample) return no(400, "sample_mode");
      if (!conn.token) return no(400, "no_meta_connection");
      const raw = Array.isArray(body.ad_account_ids) ? body.ad_account_ids : [];
      const ids = raw.map(accountId);
      if (ids.length < 1 || ids.length > 5 || ids.some((x) => x === null) || new Set(ids).size !== ids.length) {
        return no(400, ids.length > 5 ? "too_many_accounts" : "invalid_input");
      }
      const access = await checkOwnerAccess(live(), ids as string[], conn.waba_id, conn.dataset_id);
      if (!access.ok) return no(400, access.code);
      const { error } = await admin.rpc("ads_connect", {
        p_org: org, p_accounts: access.accounts, p_dataset: access.dataset?.id ?? null,
        p_dataset_name: access.dataset?.name ?? null, p_page: conn.page_id, p_token: conn.token,
        p_expires: access.expiresAt,
      });
      if (error) return no(400, dbCode(error));
      // The chosen list is the whole selection: an account left out is disconnected (its history stays).
      for (const a of await connectedAccounts(admin, org)) {
        if (!ids.includes(a.meta_account_id)) {
          await admin.rpc("ads_disconnect", { p_org: org, p_account: a.meta_account_id });
        }
      }
      await admin.from("ad_settings").update({ token_scopes: access.scopes.join(",").slice(0, 600) }).eq("org_id", org);
      await audit(admin, org, userId, "ads_accounts_connected", { accounts: ids, dataset: access.dataset?.id ?? null });
      ctx.later(runPulls(admin, { org, budgetMs: 90_000, graphVersion, sampleFiles: ctx.sampleFiles }));
      return ok({ accounts: access.accounts, dataset: access.dataset, can_manage: access.canManage,
        can_events: access.canEvents });
    }

    case "my_disconnect": {
      if (sample) return no(400, "sample_mode");
      const account = accountId(body.ad_account_id);
      if (account === null) return no(400, "invalid_input");
      const { data, error } = await admin.rpc("ads_disconnect", { p_org: org, p_account: account });
      if (error) return no(400, dbCode(error));
      await audit(admin, org, userId, "ads_account_disconnected", { account });
      return ok({ result: data ?? true });
    }

    case "my_structure": {
      const accounts = await connectedAccounts(admin, org);
      if (!accounts.length) return no(400, "not_connected");
      if (sample) {
        // The recorded account has no status or budget of its own: its campaigns and ad sets are shown running.
        const { data: objs } = await admin.from("ad_objects").select("level, meta_id, parent_meta_id, name, account_id")
          .eq("org_id", org).in("level", ["campaign", "adset"]).is("removed_at_meta", null).limit(500);
        return ok({
          sample: true, can_manage: true,
          accounts: accounts.map((a) => ({
            meta_account_id: a.meta_account_id, currency: a.currency,
            nodes: ((objs ?? []) as Body[]).filter((o) => o.account_id === a.id).map((o) => ({
              level: o.level, meta_id: o.meta_id, parent_meta_id: o.parent_meta_id, name: o.name, status: "ACTIVE",
              effective_status: "ACTIVE", daily_budget_minor: o.level === "campaign" ? 30000 : null,
              has_lifetime_budget: false,
            })),
          })),
        });
      }
      if (!conn.token) return no(400, "no_meta_connection");
      const t = live();
      const out: Record<string, unknown>[] = [];
      for (const a of accounts) {
        const s = await readStructure(t, a.meta_account_id, a.currency);
        if (!s.ok) return no(400, s.code);
        out.push({ meta_account_id: a.meta_account_id, currency: a.currency, nodes: s.nodes });
      }
      const { data: st } = await admin.from("ad_settings").select("token_scopes").eq("org_id", org).limit(1);
      const scopes = String(st?.[0]?.token_scopes ?? "");
      return ok({ sample: false, can_manage: scopes === "" || scopes.split(",").includes("ads_management"), accounts: out });
    }

    case "my_set_status":
    case "my_set_budget": {
      const budget = body.action === "my_set_budget";
      const level = String(body.level ?? "");
      const metaId = String(body.meta_id ?? "");
      if (!(budget ? ["campaign", "adset"] : ["campaign", "adset", "ad"]).includes(level) || !DIGITS.test(metaId)) {
        return no(400, "invalid_input");
      }
      if (!budget && typeof body.on !== "boolean") return no(400, "invalid_input");
      const newMinor = Number(body.daily_budget_minor);
      if (budget && (!Number.isSafeInteger(newMinor) || newMinor <= 0)) return no(400, "invalid_input");
      // Only an object of this clinic's own connected account (known from a pull) can be changed.
      const { data: objs } = await admin.from("ad_objects").select("name, account_id")
        .eq("org_id", org).eq("level", level).eq("meta_id", metaId).limit(1);
      const obj = (objs ?? [])[0] as { name: string; account_id: string } | undefined;
      const account = obj ? (await connectedAccounts(admin, org)).find((a) => a.id === obj.account_id) : undefined;
      if (!obj || !account) return no(404, "not_found");
      const { data: left } = await admin.rpc("ads_actions_left", { p_org: org });
      if (typeof left !== "number" || left <= 0) return no(429, "actions_limit");
      const log = (action: string, from: string | null, to: string, state: string, code: string | null = null) =>
        admin.rpc("ads_action_log", {
          p_org: org, p_user: userId, p_account: account.meta_account_id, p_level: level, p_meta_id: metaId,
          p_name: obj.name, p_action: action, p_from: from, p_to: to, p_state: state, p_code: code,
        });
      if (!budget) {
        const on = body.on === true;
        const action = on ? "resume" : "pause";
        const from = on ? "PAUSED" : "ACTIVE";
        const to = on ? "ACTIVE" : "PAUSED";
        if (sample) {
          await log(action, from, to, "sample");
          return ok({ sample: true, status: to });
        }
        if (!conn.token) return no(400, "no_meta_connection");
        const r = await setStatus(live(), metaId, on);
        await log(action, from, to, r.ok ? "done" : "refused", r.ok ? null : r.code);
        return r.ok ? ok({ status: to }) : no(400, r.code);
      }
      if (sample) {
        await log("budget", null, String(newMinor), "sample");
        return ok({ sample: true, daily_budget_minor: newMinor });
      }
      if (!conn.token) return no(400, "no_meta_connection");
      const t = live();
      const now = await readBudget(t, metaId, account.currency);
      if (!now.ok) return no(400, now.code);
      const refusal = budgetCheck(now.daily_budget_minor, newMinor, account.currency);
      if (refusal) return no(400, refusal, { daily_budget_minor: now.daily_budget_minor });
      const r = await setDailyBudget(t, metaId, newMinor);
      await log("budget", String(now.daily_budget_minor), String(newMinor), r.ok ? "done" : "refused", r.ok ? null : r.code);
      return r.ok ? ok({ daily_budget_minor: newMinor, was_minor: now.daily_budget_minor }) : no(400, r.code);
    }

    case "my_sync": {
      const { data: left, error } = await admin.rpc("ads_pull_now_allowed", { p_org: org });
      if (error) return no(500, "server_error");
      if (typeof left !== "number" || left <= 0) return no(429, "pull_now_limit");
      const totals = await runPulls(admin, {
        org, force: true, budgetMs: 90_000, graphVersion, sampleFiles: ctx.sampleFiles,
      });
      return ok({ ...totals, left: left - 1 });
    }

    case "my_leads_sync": {
      if (sample) return no(400, "sample_mode");
      if (!conn.token) return no(400, "no_meta_connection");
      if (!conn.page_id) return no(400, "no_page");
      return ok(await runLeadPolls(admin, { org, budgetMs: 40_000, graphVersion }));
    }

    default:
      return no(400, "invalid_input");
  }
}

// ----------------------------------------------------------------------------------------------- instant-form leads

export type LeadTotals = { clinics: number; leads: number; made: number; failed: number; code?: string };

async function ingest(admin: Db, org: string, lead: LeadFacts): Promise<"made" | "seen" | "no_phone" | "failed"> {
  const { data, error } = await admin.rpc("ads_lead_ingest", { p_org: org, p_lead: lead });
  if (error) return "failed";
  const r = String((data as Body | null)?.result ?? "failed");
  return r === "made" || r === "seen" || r === "no_phone" ? r : "failed";
}

/** A transport that may read the Page's leads: the Page's own token when the user token can get it. */
async function leadsTransport(token: string, pageId: string, graphVersion?: string) {
  const user = liveTransport(token, graphVersion);
  const pt = await pageToken(user, pageId);
  return pt ? liveTransport(pt, graphVersion) : user;
}

/** The catch-up poll: every live clinic with a Page (or one clinic), its forms' leads since the last poll. */
export async function runLeadPolls(admin: Db, opts: { org?: string | null; budgetMs: number; graphVersion?: string }):
  Promise<LeadTotals> {
  const totals: LeadTotals = { clinics: 0, leads: 0, made: 0, failed: 0 };
  const deadline = Date.now() + opts.budgetMs;
  const { data } = await admin.rpc("ads_lead_targets", { p_org: opts.org ?? null });
  for (const target of (Array.isArray(data) ? data : []) as { org_id: string; page_id: string; since: string }[]) {
    if (Date.now() >= deadline) break;
    const conn = await connOf(admin, target.org_id);
    if (!conn?.token) continue;
    const started = new Date().toISOString();
    const t = await leadsTransport(conn.token, target.page_id, opts.graphVersion);
    // One hour of overlap: a lead Meta lists late is still read; the lead id keeps it from being made twice.
    const since = Math.floor(new Date(target.since).getTime() / 1000) - 3600;
    const poll = await pollLeads(t, target.page_id, since);
    totals.clinics++;
    if (!poll.ok) {
      totals.failed++;
      if (opts.org) totals.code = poll.code;
      continue;
    }
    for (const lead of poll.leads) {
      totals.leads++;
      const r = await ingest(admin, target.org_id, lead);
      if (r === "made") totals.made++;
      if (r === "failed") totals.failed++;
    }
    await admin.rpc("ads_leads_synced", { p_org: target.org_id, p_at: started });
  }
  return totals;
}

/** One lead named by the Page webhook: { page_id, leadgen_id } (and org_id when the caller already knows it). */
export async function leadFromWebhook(admin: Db, body: Body, graphVersion?: string): Promise<Record<string, unknown>> {
  const page = String(body.page_id ?? "");
  const leadgen = String(body.leadgen_id ?? "");
  if (!DIGITS.test(page) || !/^[0-9]{1,40}$/.test(leadgen)) return { result: "invalid_input" };
  let org = typeof body.org_id === "string" && UUID.test(body.org_id) ? body.org_id : null;
  if (!org) {
    const { data } = await admin.rpc("ads_org_of_page", { p_page: page });
    org = typeof data === "string" ? data : null;
  }
  if (!org) return { result: "unknown_page" };
  const conn = await connOf(admin, org);
  if (!conn?.token || conn.mode !== "live") return { result: "not_connected" };
  const lead = await readLead(await leadsTransport(conn.token, page, graphVersion), leadgen);
  if (!lead) return { result: "not_readable" };
  return { result: await ingest(admin, org, lead) };
}
