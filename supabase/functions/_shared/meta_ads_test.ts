// Tests of the Meta ads module (specs/018 T017, extended by T020 and T033 with the sender): run with
// `deno test supabase/functions/_shared/meta_ads_test.ts`. Everything runs on the recorded sample account
// (fixtures/meta_ads_sample, read from disk here; the Edge Function reads the same files from public.ad_sample_files)
// or on a fake fetch: nothing reaches Meta.
import { assert, assertEquals, assertFalse, assertThrows } from "jsr:@std/assert@1";
import {
  checkAccess,
  classifyError,
  classifyEvents,
  cachedSampleLoader,
  cleanEvent,
  CONVERSATIONS_ACTION,
  hashPhone,
  liveTransport,
  type MetaAnswer,
  MetaAdsError,
  type MetaTransport,
  parseSpend,
  rateToPpm,
  readInsights,
  removedAds,
  runPulls,
  runSends,
  SAMPLE_ACCOUNT_ID,
  SAMPLE_FILES,
  type SampleLoader,
  SAMPLE_WABA_ID,
  sampleTransport,
  scaleDecimal,
  sendBatch,
  type SpendRow,
  throttlePct,
} from "./meta_ads.ts";

const A1 = "120000000000101";
const A4 = "120000000000104";
const A6 = "120000000000106";
const A7 = "120000000000107";
const A8 = "120000000000108";
const SECRET = "EAAG-this-is-a-secret-token-value-123456";

/** The recorded files, read from fixtures/meta_ads_sample next to this test. */
const sampleFiles: SampleLoader = async (name) =>
  JSON.parse(await Deno.readTextFile(new URL(`./fixtures/meta_ads_sample/${name}`, import.meta.url)));
const sample = (variant: string) => sampleTransport(variant, sampleFiles);

const total = (rows: SpendRow[]) => rows.reduce((s, r) => s + r.spend_minor, 0);
const row = (rows: SpendRow[], ad: string, day: string) => rows.find((r) => r.ad_id === ad && r.day === day);

/** A transport that answers debug_token with [scopes] and delegates the rest to the sample. */
function withScopes(scopes: string[]): MetaTransport {
  const s = sample("base");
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

// ------------------------------------------------------------------------------------------ the sample files

Deno.test("the sample's files: the account id matches, each file is read once, a missing file is a network error",
  async () => {
    assertEquals(String((await sampleFiles("account.json")).account_id), SAMPLE_ACCOUNT_ID);
    for (const f of SAMPLE_FILES) assert(await sampleFiles(f), f);
    const reads: string[] = [];
    const cached = cachedSampleLoader((name) => {
      reads.push(name);
      return sampleFiles(name);
    });
    const t = sampleTransport("base", cached);
    await readInsights(t, SAMPLE_ACCOUNT_ID, "2026-10-01", "2026-10-31", "EGP");
    await readInsights(t, SAMPLE_ACCOUNT_ID, "2026-10-01", "2026-10-31", "EGP");
    assertEquals(reads.length, new Set(reads).size);
    const missing = sampleTransport("base", () => Promise.reject(new Error("gone")));
    const r = await checkAccess(missing, [SAMPLE_ACCOUNT_ID], null, SAMPLE_WABA_ID);
    assertEquals(r.ok ? null : r.code, "network");
  });

// ------------------------------------------------------------------------------------------------ the check

Deno.test("checkAccess on the sample account answers its name, currency, zone and dataset", async () => {
  const r = await checkAccess(sample("base"), [SAMPLE_ACCOUNT_ID], null, SAMPLE_WABA_ID);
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
  assertEquals(await code(checkAccess(sample("broken_token"), [SAMPLE_ACCOUNT_ID], null, SAMPLE_WABA_ID)),
    "token_expired");
  assertEquals(await code(checkAccess(withScopes(["whatsapp_business_manage_events"]), [SAMPLE_ACCOUNT_ID], null,
    SAMPLE_WABA_ID)), "no_ads_read");
  assertEquals(await code(checkAccess(withScopes(["ads_read"]), [SAMPLE_ACCOUNT_ID], null, SAMPLE_WABA_ID)),
    "no_events_permission");
  assertEquals(await code(checkAccess(sample("base"), ["999"], null, SAMPLE_WABA_ID)), "account_not_assigned");
  assertEquals(await code(checkAccess(sample("base"), [SAMPLE_ACCOUNT_ID], "424242", SAMPLE_WABA_ID)),
    "dataset_not_found");
  assertEquals(await code(checkAccess(sample("base"), [SAMPLE_ACCOUNT_ID], null, null)), "no_whatsapp");
  assertEquals(await code(checkAccess(sample("base"), [SAMPLE_ACCOUNT_ID], null, "777")), "dataset_not_found");
  // A dataset given by its id is checked by that id.
  const given = await checkAccess(sample("base"), [SAMPLE_ACCOUNT_ID], "000000000000005", null);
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
  const r = await readInsights(sample("base"), SAMPLE_ACCOUNT_ID, "2026-10-01", "2026-10-31", "EGP");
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
  const r = await readInsights(sample("base"), SAMPLE_ACCOUNT_ID, "2026-10-04", "2026-10-31", "EGP");
  assert(r.ok);
  assertEquals(r.rows.length, 218);
  assert(r.rows.every((x) => x.day >= "2026-10-04"));
});

Deno.test("the corrected variant changes day 8: ad A1 130.00 and ad A7 gone; nothing else", async () => {
  const base = await readInsights(sample("base"), SAMPLE_ACCOUNT_ID, "2026-10-04", "2026-10-31", "EGP");
  const corr = await readInsights(sample("day8_corrected"), SAMPLE_ACCOUNT_ID, "2026-10-04", "2026-10-31",
    "EGP");
  assert(base.ok && corr.ok);
  assertEquals(row(corr.rows, A1, "2026-10-08")?.spend_minor, 13_000);
  assertEquals(row(corr.rows, A7, "2026-10-08"), undefined);
  assertEquals(total(corr.rows) - total(base.rows), 13_000 - 10_000 - 7_000);
});

Deno.test("throttling stops the account's pull; a broken token is told apart", async () => {
  const t = await readInsights(sample("throttled"), SAMPLE_ACCOUNT_ID, "2026-10-01", "2026-10-31", "EGP");
  assertEquals(t, { ok: false, state: "throttled", code: "meta_80000", reason: undefined, pages: 0 });
  const b = await readInsights(sample("broken_token"), SAMPLE_ACCOUNT_ID, "2026-10-01", "2026-10-31", "EGP");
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
  assertEquals(await removedAds(sample("base"), SAMPLE_ACCOUNT_ID), [A6]);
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
  const totals = await runPulls(db, { budgetMs: 10_000, sampleFiles });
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
    const totals = await runPulls(db, { budgetMs: 10_000, sampleFiles });
    assertEquals(totals.done, 0);
    // The same account is not tried twice in one call.
    assertEquals(calls.filter((c) => c.fn === "ads_pull_start").length, 1);
    assertEquals(calls.find((c) => c.fn === "ads_pull_end")?.args.p_state, state);
    assertEquals(calls.filter((c) => c.fn === "ads_mark_broken").length, broken);
    assertFalse(calls.some((c) => c.fn === "ads_pull_save"));
  }
});

// --------------------------------------------------------------------------------- sending outcomes (T033)

/** The SHA-256 of "201000018901" (the fake phone +20 100 001 8901), computed apart with Python's hashlib. */
const PH_P01 = "5adb52bf94da96efc832ff3b8ef37a35be9ddcd3f0b886fc8c34e90cebfa02f3";
const EV_ID = (n: number) => `00000000-0000-5000-8000-${String(n).padStart(12, "0")}`;
/** An event as ads_claim_outcomes builds it (research R10). */
const event = (n: number, extra: Record<string, unknown> = {}) => ({
  event_name: n % 2 ? "Purchase" : "LeadSubmitted", event_time: 1795500000 + n, event_id: EV_ID(n),
  action_source: "business_messaging", messaging_channel: "whatsapp",
  user_data: { whatsapp_business_account_id: SAMPLE_WABA_ID, ctwa_clid: `SAMPLE-CLID-${n}`, ph: [PH_P01] },
  ...(n % 2 ? { custom_data: { currency: "EGP", value: 1500 } } : {}),
  ...extra,
});

/** A fake Graph for POST /{dataset}/events: answers by a rule, records each body. */
function fakeEvents(rule: (data: Record<string, unknown>[], n: number) => { status: number; body: unknown }) {
  const bodies: Record<string, unknown>[] = [];
  const auths: (string | null)[] = [];
  const urls: string[] = [];
  const fetchFn = async (url: string, init?: RequestInit) => {
    const body = JSON.parse(String(init?.body ?? "{}"));
    bodies.push(body);
    auths.push(new Headers(init?.headers).get("Authorization"));
    urls.push(url);
    const a = rule(body.data ?? [], bodies.length);
    return new Response(JSON.stringify(a.body), { status: a.status, headers: { "content-type": "application/json" } });
  };
  return { bodies, auths, urls, fetchFn };
}
const noSleep = { sleep: () => Promise.resolve(), backoffMs: [1, 1] };

Deno.test("the phone is hashed by Meta's rule: digits with the country code, no plus, no leading zeros", async () => {
  assertEquals(await hashPhone("+20 100 001 8901"), PH_P01);
  assertEquals(await hashPhone("00201000018901"), PH_P01);
  assertEquals(await hashPhone("+---"), null);
});

Deno.test("only the allowed keys leave; a plain phone is hashed, never sent; nothing medical passes", async () => {
  const dirty = {
    ...event(1), full_name: "Sample person", note: "tooth pain", doctor: "Dr X", service: "Root canal",
    user_data: { ph: ["+20 100 001 8901"], fn: "sample", em: "a@b.c", ctwa_clid: "SAMPLE-CLID-1", page_id: "5",
      whatsapp_business_account_id: SAMPLE_WABA_ID },
    custom_data: { currency: "EGP", value: 1500, content_name: "Root canal" },
  };
  const c = await cleanEvent(dirty);
  assert(c);
  assertEquals(Object.keys(c!).sort(),
    ["action_source", "custom_data", "event_id", "event_name", "event_time", "messaging_channel", "user_data"]);
  assertEquals(Object.keys(c!.user_data as object).sort(), ["ctwa_clid", "page_id", "ph", "whatsapp_business_account_id"]);
  assertEquals((c!.user_data as { ph: string[] }).ph, [PH_P01]);
  assertEquals(c!.custom_data, { currency: "EGP", value: 1500 });
  const text = JSON.stringify(c);
  for (const w of ["Sample person", "tooth", "Dr X", "Root canal", "+20", "201000018901", "a@b.c"]) {
    assertFalse(text.includes(w), w);
  }
  assertEquals(await cleanEvent({ ...event(2), event_id: "not-a-uuid" }), null);
});

Deno.test("an offline event (specs/023) keeps physical_store and only hashed ph, external_id and country", async () => {
  const c = await cleanEvent({
    event_name: "Schedule", event_time: 1795500000, event_id: EV_ID(7), action_source: "physical_store",
    messaging_channel: "whatsapp", full_name: "Sample person", doctor: "Dr X",
    user_data: { ph: ["+20 100 001 8901"], external_id: ["0d4f0a6e-1111-4c4c-8888-000000000023"], country: ["EG"],
      ctwa_clid: "SAMPLE-CLID-7", whatsapp_business_account_id: SAMPLE_WABA_ID, fn: "sample" },
    custom_data: { currency: "EGP", value: 300, content_name: "Root canal" },
  });
  assert(c);
  assertEquals(c!.action_source, "physical_store");
  assertEquals(Object.keys(c!).sort(), ["action_source", "custom_data", "event_id", "event_name", "event_time", "user_data"]);
  const u = c!.user_data as Record<string, string[]>;
  assertEquals(Object.keys(u).sort(), ["country", "external_id", "ph"]);
  assertEquals(u.ph, [PH_P01]);
  for (const k of ["country", "external_id", "ph"]) assert(/^[0-9a-f]{64}$/.test(u[k][0]), k);
  const eg = [...new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode("eg")))]
    .map((b) => b.toString(16).padStart(2, "0")).join("");
  assertEquals(u.country, [eg]);
  assertFalse(JSON.stringify(c).match(/Sample person|Dr X|Root canal|SAMPLE-CLID|\+20/) !== null);
});

Deno.test("a batch goes in one request with the test code in test mode; the token only in the header", async () => {
  const g = fakeEvents((data) => ({ status: 200, body: { events_received: data.length, fbtrace_id: "T" } }));
  const r = await sendBatch(liveTransport(SECRET, "v26.0", g.fetchFn), "000000000000005", [event(1), event(2)],
    "TEST123", noSleep);
  assertEquals(g.bodies.length, 1);
  assertEquals(g.bodies[0].test_event_code, "TEST123");
  assertEquals((g.bodies[0].data as unknown[]).length, 2);
  assertEquals(g.urls[0], "https://graph.facebook.com/v26.0/000000000000005/events");
  assertEquals(g.auths[0], `Bearer ${SECRET}`);
  assertEquals(r.map((x) => x.result), ["accepted", "accepted"]);
  assertEquals(r[0].answer, { events_received: 2, fbtrace_id: "T" });
  const live = fakeEvents((data) => ({ status: 200, body: { events_received: data.length } }));
  await sendBatch(liveTransport(SECRET, "v26.0", live.fetchFn), "000000000000005", [event(3)], null, noSleep);
  assertFalse("test_event_code" in live.bodies[0]);
});

Deno.test("a refused batch is split: each event alone once, the bad one refused with Meta's code", async () => {
  const bad = EV_ID(2);
  const g = fakeEvents((data) =>
    data.some((e) => e.event_id === bad)
      ? { status: 400, body: { error: { code: 100, error_subcode: 2804066, message: "Invalid parameter",
          error_user_msg: "The event LeadSubmitted is restricted for this dataset.", fbtrace_id: "X" } } }
      : { status: 200, body: { events_received: data.length } }
  );
  const r = await sendBatch(liveTransport(SECRET, "v26.0", g.fetchFn), "000000000000005",
    [event(1), event(2), event(3)], null, noSleep);
  assertEquals(g.bodies.length, 4); // the batch, then each alone
  assertEquals(g.bodies.slice(1).map((b) => (b.data as unknown[]).length), [1, 1, 1]);
  assertEquals(r.map((x) => `${x.event_id.slice(-1)}:${x.result}`), ["1:accepted", "2:refused", "3:accepted"]);
  const refused = r.find((x) => x.result === "refused")!;
  assertEquals([refused.code, refused.subcode], [100, 2804066]);
  assert(refused.message!.includes("restricted"));
  assertFalse(JSON.stringify(refused.answer).includes("SAMPLE-CLID"));
});

Deno.test("Meta down or busy: tried again with backoff, then the events wait; a broken token is told apart", async () => {
  const waits: number[] = [];
  const g = fakeEvents(() => ({ status: 503, body: { error: { code: 2, message: "Service unavailable" } } }));
  const r = await sendBatch(liveTransport(SECRET, "v26.0", g.fetchFn), "000000000000005", [event(1), event(2)], null,
    { sleep: (ms) => { waits.push(ms); return Promise.resolve(); }, backoffMs: [1000, 4000] });
  assertEquals(g.bodies.length, 3);
  assertEquals(waits, [1000, 4000]);
  assertEquals(r.map((x) => x.result), ["waiting", "waiting"]);
  const b = fakeEvents(() => ({ status: 400, body: { error: { code: 190, error_subcode: 463, message: "expired" } } }));
  const rb = await sendBatch(liveTransport(SECRET, "v26.0", b.fetchFn), "000000000000005", [event(1), event(2)], null,
    noSleep);
  assertEquals(b.bodies.length, 1);
  assertEquals(rb.map((x) => `${x.result}:${x.reason}`), ["broken:token_expired", "broken:token_expired"]);
  assertEquals(classifyEvents({ status: 400, body: { error: { code: 80004 } }, headers: {} }).kind, "passing");
});

Deno.test("runSends: a sample clinic never calls fetch; answers are saved per event; test mode carries the code", async () => {
  const realFetch = globalThis.fetch;
  let fetched = 0;
  globalThis.fetch = (() => { fetched++; return Promise.reject(new Error("no network in the sample")); }) as typeof fetch;
  try {
    const calls: { fn: string; args: Record<string, unknown> }[] = [];
    let claimed = false;
    const db = {
      rpc(fn: string, args: Record<string, unknown> = {}) {
        calls.push({ fn, args });
        if (fn === "ads_claim_outcomes") {
          const first = !claimed;
          claimed = true;
          return Promise.resolve({ data: first ? [{ org_id: "o1", dataset_id: "000000000000005", mode: "sample",
            test_mode: true, sample_variant: "base", events: [event(1), event(2)] }] : [], error: null });
        }
        if (fn === "ads_token_for") return Promise.resolve({ data: [{ token: null, test_code: "SAMPLE1" }], error: null });
        return Promise.resolve({ data: { accepted: 2 }, error: null });
      },
    };
    const totals = await runSends(db, { budgetMs: 10_000, sampleFiles, ...noSleep });
    assertEquals(fetched, 0);
    assertEquals(totals, { accepted: 2, refused: 0, waiting: 0, broken: 0, events: 2 });
    const saved = calls.find((c) => c.fn === "ads_outcome_results")!.args.p_results as Record<string, unknown>[];
    assertEquals(saved.map((x) => `${x.org_id}:${x.result}`), ["o1:accepted", "o1:accepted"]);
    // A live clinic in test mode sends the stored test code; with no code stored it sends nothing (never live).
    const g = fakeEvents((data) => ({ status: 200, body: { events_received: data.length } }));
    for (const code of ["TESTLIVE", null]) {
      let done = false;
      const live = {
        rpc(fn: string) {
          if (fn === "ads_claim_outcomes") {
            const d = done ? [] : [{ org_id: "o2", dataset_id: "000000000000005", mode: "live", test_mode: true,
              sample_variant: "base", events: [event(3)] }];
            done = true;
            return Promise.resolve({ data: d, error: null });
          }
          if (fn === "ads_token_for") return Promise.resolve({ data: [{ token: SECRET, test_code: code }], error: null });
          return Promise.resolve({ data: null, error: null });
        },
      };
      const before = g.bodies.length;
      const t = await runSends(live, {
        budgetMs: 10_000, sampleFiles, transportFor: (_r, tok) => liveTransport(tok!, "v26.0", g.fetchFn), ...noSleep,
      });
      if (code) {
        assertEquals(g.bodies[before].test_event_code, "TESTLIVE");
        assertEquals(t.accepted, 1);
      } else {
        assertEquals(g.bodies.length, before);
        assertEquals(t.waiting, 1);
      }
    }
  } finally {
    globalThis.fetch = realFetch;
  }
});

Deno.test("the sample's broken variant breaks the send as it breaks the pull", async () => {
  const r = await sendBatch(sample("broken_token"), "000000000000005", [event(1)], null, noSleep);
  assertEquals(r.map((x) => x.result), ["broken"]);
});
