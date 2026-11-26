// The WhatsApp side of the night (specs/017 R13a spend reconciliation, specs/019 R16/R18 number health), shared by
// platform-admin's engine actions `spend_reconcile` and `wa_health` (kept for the console and by hand) and by
// meta-ads `nightly` (specs/023: the night's one Edge call). Each takes the service-role client and a time budget and
// answers its totals; it never throws for one clinic's failure (that clinic is written to platform_audit or saved as a
// failed reading and tried again the next night). A database failure reading the targets throws `server_error`.
// No token is ever logged or returned.
import { type FetchLike, readHealth } from "./wa_health.ts";

/** The database calls these need (a SupabaseClient fits; the Deno test passes a fake). */
export type NightDb = {
  rpc(fn: string, args?: Record<string, unknown>): PromiseLike<{ data: unknown; error: unknown }>;
  from(table: string): { insert(row: Record<string, unknown>): PromiseLike<unknown> };
};

export type NightTotals = { checked: number; saved: number; failed: number };

export type NightOptions = {
  budgetMs: number;
  graphVersion?: string;
  fetchFn?: FetchLike;
  /** Waits between two health readings (5 a second); the test passes a no-op. */
  sleep?: (ms: number) => Promise<void>;
  now?: () => number;
};

const realSleep = (ms: number) => new Promise<void>((r) => setTimeout(r, ms));

async function tokenFor(db: NightDb, connectionId: string): Promise<string> {
  const { data } = await db.rpc("wa_token_for", { p_connection: connectionId });
  const row = Array.isArray(data) ? data[0] : data;
  return (row as { token?: unknown } | null)?.token ? String((row as { token: unknown }).token) : "";
}

type SpendTarget = {
  org_id: string; connection_id: string; business_id: string; day: string; day_start: string; day_end: string;
};

/**
 * The nightly reconciliation (specs/017 R13a): for each connected clinic, Meta's pricing analytics of its WhatsApp
 * account for the clinic's previous day, summed over pricing categories, against our own total. A failure of any kind
 * never overwrites anything: it writes one platform_audit `spend_reconcile_failed` row and the clinic is tried again
 * the next night.
 */
export async function spendReconcile(db: NightDb, opts: NightOptions): Promise<NightTotals> {
  const now = opts.now ?? Date.now;
  const { data, error } = await db.rpc("spend_reconcile_targets");
  if (error) throw new Error("server_error");
  const targets = (Array.isArray(data) ? data : []) as SpendTarget[];
  const started = now();
  let saved = 0;
  let failed = 0;
  for (const t of targets) {
    if (now() - started > opts.budgetMs) break; // the rest wait for tomorrow night
    const result = await metaDayCost(db, t, opts);
    if (typeof result === "string") {
      failed++;
      await db.from("platform_audit").insert({
        admin_id: null, action: "spend_reconcile_failed", org_id: t.org_id, detail: { day: t.day, code: result },
      });
      continue;
    }
    const { error: saveError } = await db.rpc("spend_reconcile_save", {
      p_org: t.org_id, p_day: t.day, p_meta_usd_micro: result,
    });
    if (saveError) {
      failed++;
      continue;
    }
    saved++;
  }
  return { checked: targets.length, saved, failed };
}

/** Meta's cost of one clinic day in µUSD, or a failure code. */
async function metaDayCost(db: NightDb, t: SpendTarget, opts: NightOptions): Promise<number | string> {
  const token = await tokenFor(db, t.connection_id);
  if (!token) return "no_token";
  const since = Math.floor(Date.parse(t.day_start) / 1000);
  const until = Math.floor(Date.parse(t.day_end) / 1000);
  if (!Number.isFinite(since) || !Number.isFinite(until) || until <= since) return "bad_day";
  const fields = `currency,pricing_analytics.start(${since}).end(${until}).granularity(HALF_HOUR)` +
    `.dimensions(["PRICING_CATEGORY"])`;
  const graph = `https://graph.facebook.com/${opts.graphVersion ?? "v26.0"}`;
  let body: Record<string, unknown>;
  try {
    const res = await (opts.fetchFn ?? fetch)(
      `${graph}/${encodeURIComponent(t.business_id)}?fields=${encodeURIComponent(fields)}`,
      { headers: { Authorization: `Bearer ${token}` }, signal: AbortSignal.timeout(15_000) },
    );
    body = await res.json();
    if (!res.ok) {
      const code = (body?.error as Record<string, unknown> | undefined)?.code;
      return `meta_${typeof code === "number" ? code : res.status}`;
    }
  } catch {
    return "network";
  }
  const currency = typeof body.currency === "string" ? body.currency : null;
  if (currency !== null && currency !== "USD") return `currency_${currency.slice(0, 3)}`;
  const analytics = body.pricing_analytics as { data?: unknown } | undefined;
  if (!analytics || !Array.isArray(analytics.data)) return "no_analytics";
  let total = 0;
  for (const group of analytics.data as Array<{ data_points?: unknown }>) {
    if (!Array.isArray(group?.data_points)) return "bad_shape";
    for (const p of group.data_points as Array<{ cost?: unknown }>) {
      if (p.cost === undefined || p.cost === null) continue;
      const cost = Number(p.cost);
      if (!Number.isFinite(cost) || cost < 0) return "bad_cost";
      total += cost;
    }
  }
  return Math.round(total * 1_000_000);
}

type HealthTarget = { connection_id: string; org_id: string; phone_number_id: string };

/**
 * The nightly reading of each connected WhatsApp number (specs/019 R16, R18): at most 5 calls a second, until done or
 * the budget (the rest are read the next night). wa_health_save maps and stores each reading; an expired token
 * (190 / 102) marks the connection broken as 016 does; any other failure writes wa_health_failed once a day per clinic.
 */
export async function waHealth(db: NightDb, opts: NightOptions): Promise<NightTotals> {
  const now = opts.now ?? Date.now;
  const sleep = opts.sleep ?? realSleep;
  const { data, error } = await db.rpc("wa_health_targets");
  if (error) throw new Error("server_error");
  const targets = (Array.isArray(data) ? data : []) as HealthTarget[];
  const started = now();
  let saved = 0;
  let failed = 0;
  for (const t of targets) {
    if (now() - started > opts.budgetMs) break;
    const tick = now();
    const token = await tokenFor(db, t.connection_id);
    const reading = token
      ? await readHealth(opts.fetchFn ?? fetch, opts.graphVersion ?? "v26.0", t.phone_number_id, token)
      : { code: "no_token" };
    const { error: saveError } = await db.rpc("wa_health_save", {
      p_connection: t.connection_id,
      p_reading: { ...reading, source: "poll" },
    });
    if (saveError || "code" in reading) failed++;
    else saved++;
    const wait = 200 - (now() - tick); // 5 a second
    if (wait > 0) await sleep(wait);
  }
  return { checked: targets.length, saved, failed };
}
