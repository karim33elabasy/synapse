// Tests of the Meta ads module (specs/018 T017, extended by T020; T033 adds the sender): run with
// `deno test supabase/functions/_shared/meta_ads_test.ts`. Everything runs on the recorded sample account
// (fixtures/meta_ads_sample) or on a fake fetch: nothing reaches Meta.
import { assert, assertEquals, assertFalse, assertThrows } from "jsr:@std/assert@1";
import {
  checkAccess,
  classifyError,
  CONVERSATIONS_ACTION,
  liveTransport,
  type MetaAnswer,
  MetaAdsError,
  type MetaTransport,
  parseSpend,
  rateToPpm,
  readInsights,
  removedAds,
  runPulls,
  SAMPLE_ACCOUNT_ID,
  SAMPLE_WABA_ID,
  sampleTransport,
  scaleDecimal,
  type SpendRow,
  throttlePct,
} from "./meta_ads.ts";

const A1 = "120000000000101";
const A4 = "120000000000104";
const A6 = "120000000000106";
const A7 = "120000000000107";
const A8 = "120000000000108";
const SECRET = "EAAG-this-is-a-secret-token-value-123456";

const total = (rows: SpendRow[]) => rows.reduce((s, r) => s + r.spend_minor, 0);
const row = (rows: SpendRow[], ad: string, day: string) => rows.find((r) => r.ad_id === ad && r.day === day);

/** A transport that answers debug_token with [scopes] and delegates the rest to the sample. */
function withScopes(scopes: string[]): MetaTransport {
  const s = sampleTransport("base");
  return {
    ...s,
    kind: "sample",
    get: (path, params) =>
      path === "debug_token"
        ? Promise.resolve({ status: 200, body: { data: { is_valid: true, scopes, expires_at: 0 } }, headers: {} })
        : s.get(path, params),
    next: s.next,
    post: s.post,
  };
}

// ------------------------------------------------------------------------------------------------ the check

Deno.test("checkAccess on the sample account answers its name, currency, zone and dataset", async () => {
  const r = await checkAccess(sampleTransport("base"), [SAMPLE_ACCOUNT_ID], null, SAMPLE_WABA_ID);
  assert(r.ok);
  assertEquals(r.accounts, [{
    meta_account_id: SAMPLE_ACCOUNT_ID, name: "Sample clinic ads", currency: "EGP", timezone_name: "Africa/Cairo",
    meta_status: 1,
  }]);
  assertEquals(r.dataset, { id: "000000000000005", name: "Sample clinic WhatsApp events" });
  assertEquals(r.expiresAt, null);
});

Deno.test("checkAccess names the first missing thing", async () => {
  const code = async (p: Promise<{ ok: boolean; code?: string }>) => ((await p) as { code?: string }).code;
  assertEquals(await code(checkAccess(sampleTransport("broken_token"), [SAMPLE_ACCOUNT_ID], null, SAMPLE_WABA_ID)),
    "token_expired");
  assertEquals(await code(checkAccess(withScopes(["whatsapp_business_manage_events"]), [SAMPLE_ACCOUNT_ID], null,
    SAMPLE_WABA_ID)), "no_ads_read");
  assertEquals(await code(checkAccess(withScopes(["ads_read"]), [SAMPLE_ACCOUNT_ID], null, SAMPLE_WABA_ID)),
    "no_events_permission");
  assertEquals(await code(checkAccess(sampleTransport("base"), ["999"], null, SAMPLE_WABA_ID)), "account_not_assigned");
  assertEquals(await code(checkAccess(sampleTransport("base"), [SAMPLE_ACCOUNT_ID], "424242", SAMPLE_WABA_ID)),
    "dataset_not_found");
  assertEquals(await code(checkAccess(sampleTransport("base"), [SAMPLE_ACCOUNT_ID], null, null)), "no_whatsapp");
  assertEquals(await code(checkAccess(sampleTransport("base"), [SAMPLE_ACCOUNT_ID], null, "777")), "dataset_not_found");
  // A dataset given by its id is checked by that id.
  const given = await checkAccess(sampleTransport("base"), [SAMPLE_ACCOUNT_ID], "000000000000005", null);
  assert(given.ok);
});

// --------------------------------------------------------------------------------------------- money (R2, R21)

Deno.test("spend is parsed to integer minor units by the currency's exponent, never through a float", () => {
  assertEquals(parseSpend("40.5", "EGP"), 4050);
  assertEquals(parseSpend("100.00", "EGP"), 10000);
  assertEquals(parseSpend("50", "USD"), 5000);
  assertEquals(parseSpend("0.1", "SAR"), 10);
  assertEquals(parseSpend("1.234", "KWD"), 1234);
  assertEquals(parseSpend("1.2345", "KWD"), 1235); // half away from zero
  assertEquals(parseSpend("1.2344", "BHD"), 1234);
  assertEquals(parseSpend("1500", "JPY"), 1500);
  assertEquals(parseSpend("1500.5", "JPY"), 1501);
  // 0.1 + 0.2 style traps: exact for amounts a float would round.
  assertEquals(parseSpend("0.29", "EGP"), 29);
  assertEquals(parseSpend("1.005", "EGP"), 101);
  assertEquals(parseSpend("90071992547409.91", "EGP"), 9007199254740991);
  assertEquals(scaleDecimal("123456789012345678.99", 2), 12345678901234567899n);
});

Deno.test("an unknown currency or a bad amount stops the save", () => {
  assertThrows(() => parseSpend("10", "XYZ"), MetaAdsError, "unknown_currency");
  for (const bad of ["-1", "1e3", "1,5", "", " ", "NaN", "0x10", "90071992547409.92"]) {
    assertThrows(() => parseSpend(bad, "EGP"), MetaAdsError);
  }
});

Deno.test("a monthly rate becomes rate_ppm of minor units", () => {
  assertEquals(rateToPpm("50.10", "USD", "EGP"), 50_100_000);
  assertEquals(rateToPpm("160.5", "KWD", "EGP"), 16_050_000); // fils → piastres
  assertEquals(rateToPpm("13.36", "SAR", "EGP"), 13_360_000);
  assertEquals(rateToPpm("0.0062", "EGP", "KWD"), 62_000);
  assertThrows(() => rateToPpm("0", "USD", "EGP"), MetaAdsError);
  assertThrows(() => rateToPpm("50.1", "USD", "XYZ"), MetaAdsError, "unknown_currency");
});

// ------------------------------------------------------------------------------------------- reading (R1, R7)

Deno.test("the base variant reads October in three pages: 242 rows, 13,485.50 EGP", async () => {
  const r = await readInsights(sampleTransport("base"), SAMPLE_ACCOUNT_ID, "2026-10-01", "2026-10-31", "EGP");
  assert(r.ok);
  assertEquals(r.pages, 3);
  assertEquals(r.rows.length, 242);
  assertEquals(total(r.rows), 1_348_550);
  // Renamed ad: the rows carry the name of their day; the database keeps the latest.
  assertEquals(row(r.rows, A4, "2026-10-19")?.ad_name, "Family plan");
  assertEquals(row(r.rows, A4, "2026-10-20")?.ad_name, "Family plan v2");
  // Removed ad: no rows after day 25.
  assertEquals(r.rows.filter((x) => x.ad_id === A6).length, 25);
  // Conversations: the action of R7, null where Meta returns none.
  assertEquals(row(r.rows, A1, "2026-10-10")?.meta_conversations, 12);
  assert(r.rows.filter((x) => x.ad_id === A8).every((x) => x.meta_conversations === null));
  assertEquals(CONVERSATIONS_ACTION, "onsite_conversion.messaging_conversation_started_7d");
});

Deno.test("only the asked range comes back (the nightly 28 days of a sample clinic)", async () => {
  const r = await readInsights(sampleTransport("base"), SAMPLE_ACCOUNT_ID, "2026-10-04", "2026-10-31", "EGP");
  assert(r.ok);
  assertEquals(r.rows.length, 218);
  assert(r.rows.every((x) => x.day >= "2026-10-04"));
});

Deno.test("the corrected variant changes day 8: ad A1 130.00 and ad A7 gone; nothing else", async () => {
  const base = await readInsights(sampleTransport("base"), SAMPLE_ACCOUNT_ID, "2026-10-04", "2026-10-31", "EGP");
  const corr = await readInsights(sampleTransport("day8_corrected"), SAMPLE_ACCOUNT_ID, "2026-10-04", "2026-10-31",
    "EGP");
  assert(base.ok && corr.ok);
  assertEquals(row(corr.rows, A1, "2026-10-08")?.spend_minor, 13_000);
  assertEquals(row(corr.rows, A7, "2026-10-08"), undefined);
  assertEquals(total(corr.rows) - total(base.rows), 13_000 - 10_000 - 7_000);
});

Deno.test("throttling stops the account's pull; a broken token is told apart", async () => {
  const t = await readInsights(sampleTransport("throttled"), SAMPLE_ACCOUNT_ID, "2026-10-01", "2026-10-31", "EGP");
  assertEquals(t, { ok: false, state: "throttled", code: "meta_80000", reason: undefined, pages: 0 });
  const b = await readInsights(sampleTransport("broken_token"), SAMPLE_ACCOUNT_ID, "2026-10-01", "2026-10-31", "EGP");
  assertEquals(b, { ok: false, state: "broken", code: "meta_190", reason: "token_expired", pages: 0 });
  const err = (code: number, sub?: number): MetaAnswer =>
    ({ status: 400, body: { error: { code, error_subcode: sub } }, headers: {} });
  assertEquals(classifyError(err(4)).state, "throttled");
  assertEquals(classifyError(err(17)).state, "throttled");
  assertEquals(classifyError(err(613)).state, "throttled");
  assertEquals(classifyError(err(80014)).state, "throttled");
  assertEquals(classifyError(err(190, 460)).reason, "token_revoked");
  assertEquals(classifyError(err(102)).reason, "token_expired");
  assertEquals(classifyError(err(1)), { state: "failed", code: "meta_1" });
  assertEquals(throttlePct({ "x-fb-ads-insights-throttle": '{"app_id_util_pct":12.5,"acc_id_util_pct":80}' }), 80);
  assertEquals(throttlePct({}), 0);
});

Deno.test("the sample reports the removed ad", async () => {
  assertEquals(await removedAds(sampleTransport("base"), SAMPLE_ACCOUNT_ID), [A6]);
});

// ------------------------------------------------------------------------------- live transport on a fake fetch

/** A fake Graph API: two pages, the second with a throttle header when [hot]. Records what was asked. */
function fakeGraph(opts: { hot?: boolean; failWith?: string } = {}) {
  const asked: { url: string; auth: string | null }[] = [];
  const page = (n: number, next: string | null) => ({
    data: [{
      account_currency: "USD", campaign_id: "1", campaign_name: "C", adset_id: "2", adset_name: "S", ad_id: String(10 + n),
      ad_name: "Ad", spend: "12.34", impressions: "5", clicks: "1", date_start: "2026-11-01", date_stop: "2026-11-01",
      actions: [{ action_type: CONVERSATIONS_ACTION, value: "3" }],
    }],
    paging: next ? { next } : {},
  });
  const fetchFn = (url: string, init?: RequestInit) => {
    const auth = new Headers(init?.headers).get("Authorization");
    asked.push({ url, auth });
    if (opts.failWith) return Promise.reject(new Error(`${opts.failWith} ${url} ${auth}`));
    const second = url.includes("after=P2");
    const body = second ? page(2, opts.hot ? "https://graph.facebook.com/v26.0/act_9/insights?after=P3" : null)
      : page(1, "https://graph.facebook.com/v26.0/act_9/insights?after=P2");
    const headers = new Headers({ "content-type": "application/json" });
    if (second && opts.hot) headers.set("x-fb-ads-insights-throttle", '{"app_id_util_pct":10,"acc_id_util_pct":76}');
    return Promise.resolve(new Response(JSON.stringify(body), { status: 200, headers }));
  };
  return { asked, fetchFn };
}

Deno.test("the live reader follows paging.next and sends the token only in the Authorization header", async () => {
  const g = fakeGraph();
  const r = await readInsights(liveTransport(SECRET, "v26.0", g.fetchFn), "9", "2026-11-01", "2026-11-01", "USD");
  assert(r.ok);
  assertEquals(r.pages, 2);
  assertEquals(r.rows.map((x) => x.spend_minor), [1234, 1234]);
  assertEquals(r.rows[0].meta_conversations, 3);
  assert(g.asked.every((a) => a.auth === `Bearer ${SECRET}` && !a.url.includes(SECRET)));
  assert(g.asked[0].url.startsWith("https://graph.facebook.com/v26.0/act_9/insights?"));
  assert(g.asked[0].url.includes("time_increment=1") && g.asked[0].url.includes("level=ad"));
});

Deno.test("at 75% of the hourly limit the pull stops before the next page", async () => {
  const g = fakeGraph({ hot: true });
  const r = await readInsights(liveTransport(SECRET, "v26.0", g.fetchFn), "9", "2026-11-01", "2026-11-01", "USD");
  assertEquals(r, { ok: false, state: "throttled", code: "throttle_75", pages: 2 });
  assertEquals(g.asked.length, 2);
});

Deno.test("no token value appears in an error, a result or a log line", async () => {
  const lines: string[] = [];
  const orig = { log: console.log, error: console.error, warn: console.warn };
  console.log = console.error = console.warn = (...a: unknown[]) => lines.push(a.map(String).join(" "));
  try {
    const g = fakeGraph({ failWith: "boom" });
    const t = liveTransport(SECRET, "v26.0", g.fetchFn);
    const r = await readInsights(t, "9", "2026-11-01", "2026-11-01", "USD");
    assertEquals(r, { ok: false, state: "failed", code: "network", pages: 0 });
    const a = await checkAccess(t, ["9"], null, "8");
    assertEquals(a, { ok: false, code: "network" });
    let thrown = "";
    try {
      await t.get("act_9");
    } catch (e) {
      thrown = `${e} ${(e as Error).message} ${(e as Error).stack ?? ""}`;
    }
    assert(thrown.includes("network"));
    for (const s of [JSON.stringify(r), JSON.stringify(a), thrown, ...lines]) assertFalse(s.includes(SECRET));
  } finally {
    Object.assign(console, orig);
  }
});

// ----------------------------------------------------------------------------------------- the pull loop (R4)

Deno.test("runPulls saves the sample's range once, then has nothing left", async () => {
  const calls: { fn: string; args: Record<string, unknown> }[] = [];
  let pulled = false;
  const target = {
    org_id: "o", account_id: "a", meta_account_id: SAMPLE_ACCOUNT_ID, kind: "first", from_day: "2026-10-01",
    to_day: "2026-10-31", mode: "sample", sample_variant: "base", currency: "EGP", is_sample: true,
  };
  const db = {
    rpc(fn: string, args: Record<string, unknown> = {}) {
      calls.push({ fn, args });
      if (fn === "ads_pull_targets") return Promise.resolve({ data: pulled ? [] : [target], error: null });
      if (fn === "ads_pull_start") return Promise.resolve({ data: "run-1", error: null });
      if (fn === "ads_pull_save") {
        pulled = true;
        return Promise.resolve({ data: { result: "done" }, error: null });
      }
      return Promise.resolve({ data: null, error: null });
    },
  };
  const totals = await runPulls(db, { budgetMs: 10_000 });
  assertEquals(totals, { done: 1, throttled: 0, failed: 0, broken: 0, rows: 242 });
  const save = calls.find((c) => c.fn === "ads_pull_save")!;
  assertEquals((save.args.p_rows as SpendRow[]).length, 242);
  assertEquals(save.args.p_removed, [A6]);
  assertEquals(save.args.p_pages, 3);
  assertFalse(calls.some((c) => c.fn === "ads_token_for")); // a sample clinic has no token
});

Deno.test("runPulls ends a throttled run and a broken one, and marks the clinic broken", async () => {
  for (const [variant, state, broken] of [["throttled", "throttled", 0], ["broken_token", "failed", 1]] as const) {
    const calls: { fn: string; args: Record<string, unknown> }[] = [];
    const target = {
      org_id: "o", account_id: "a", meta_account_id: SAMPLE_ACCOUNT_ID, kind: "nightly", from_day: "2026-10-04",
      to_day: "2026-10-31", mode: "sample", sample_variant: variant, currency: "EGP", is_sample: true,
    };
    const db = {
      rpc(fn: string, args: Record<string, unknown> = {}) {
        calls.push({ fn, args });
        if (fn === "ads_pull_targets") return Promise.resolve({ data: [target], error: null });
        if (fn === "ads_pull_start") return Promise.resolve({ data: "run-1", error: null });
        return Promise.resolve({ data: null, error: null });
      },
    };
    const totals = await runPulls(db, { budgetMs: 10_000 });
    assertEquals(totals.done, 0);
    // The same account is not tried twice in one call.
    assertEquals(calls.filter((c) => c.fn === "ads_pull_start").length, 1);
    assertEquals(calls.find((c) => c.fn === "ads_pull_end")?.args.p_state, state);
    assertEquals(calls.filter((c) => c.fn === "ads_mark_broken").length, broken);
    assertFalse(calls.some((c) => c.fn === "ads_pull_save"));
  }
});
