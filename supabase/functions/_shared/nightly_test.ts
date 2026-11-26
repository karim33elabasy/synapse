// Tests of the night's one call (specs/023 US3): run with `deno test supabase/functions/_shared/nightly_test.ts`.
// The runner (_shared/nightly.ts) and the WhatsApp steps (_shared/wa_nightly.ts) on fakes: nothing reaches Meta.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { MIN_STEP_MS, type NightStep, runNightly } from "./nightly.ts";
import { type NightDb, spendReconcile, waHealth } from "./wa_nightly.ts";

/** A clock the steps move forward by hand. */
function clock() {
  let t = 1_000_000;
  return { now: () => t, add: (ms: number) => (t += ms) };
}

Deno.test("the steps run in order, each on its own: one failure never stops the next", async () => {
  const c = clock();
  const order: string[] = [];
  const step = (name: string, fn: () => unknown): NightStep => ({
    name, capMs: 50_000, run: async () => {
      order.push(name);
      c.add(1_000);
      return await fn();
    },
  });
  const r = await runNightly([
    step("pull", () => ({ done: 1 })),
    step("send", () => {
      throw new Error("server_error");
    }),
    step("spend_reconcile", () => {
      throw new Error("Bearer EAAG-secret token=abc 201000018301");
    }),
    step("wa_health", () => ({ checked: 2 })),
  ], { budgetMs: 130_000, now: c.now });
  assertEquals(order, ["pull", "send", "spend_reconcile", "wa_health"]);
  assertEquals(r.steps.map((s) => `${s.name}:${s.ok}`), ["pull:true", "send:false", "spend_reconcile:false", "wa_health:true"]);
  assertEquals(r.steps[1].error, "server_error");
  // A failure that is not a short code comes back as "error": no token, phone or message leaves.
  assertEquals(r.steps[2].error, "error");
  assertEquals(r.steps[0].result, { done: 1 });
  assertEquals(r.ms, 4_000);
});

Deno.test("each step gets min(its cap, what is left); a step reached with too little time waits for tomorrow", async () => {
  const c = clock();
  const given: number[] = [];
  const step = (name: string, capMs: number, spend: number): NightStep => ({
    name, capMs, run: (budget) => {
      given.push(budget);
      c.add(spend);
      return Promise.resolve(name);
    },
  });
  const r = await runNightly([
    step("pull", 50_000, 50_000),
    step("send", 40_000, 40_000),
    step("spend_reconcile", 20_000, 38_000),
    step("wa_health", 25_000, 1),
  ], { budgetMs: 130_000, now: c.now });
  assertEquals(given, [50_000, 40_000, 20_000]);
  assertEquals(r.steps[3], { name: "wa_health", ok: false, ms: 0, skipped: "no_time" });
  assert(130_000 - 128_000 < MIN_STEP_MS);
});

/** A fake database: the targets, the token and every write. */
function fakeDb(targets: Record<string, unknown[]>, token = "test-token") {
  const calls: { fn: string; args?: Record<string, unknown> }[] = [];
  const audit: Record<string, unknown>[] = [];
  const db: NightDb = {
    rpc: (fn, args) => {
      calls.push({ fn, args });
      if (fn in targets) return Promise.resolve({ data: targets[fn], error: null });
      if (fn === "wa_token_for") return Promise.resolve({ data: [{ token }], error: null });
      return Promise.resolve({ data: 0, error: null });
    },
    from: () => ({
      insert: (row) => {
        audit.push(row);
        return Promise.resolve({ error: null });
      },
    }),
  };
  return { db, calls, audit };
}

const answer = (status: number, body: unknown) =>
  Promise.resolve(new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } }));

Deno.test("spend_reconcile saves Meta's day in µUSD and audits a refusal; the token only in the header", async () => {
  const day = { day: "2026-11-25", day_start: "2026-11-24T22:00:00Z", day_end: "2026-11-25T22:00:00Z" };
  const { db, calls, audit } = fakeDb({
    spend_reconcile_targets: [
      { org_id: "o1", connection_id: "c1", business_id: "111", ...day },
      { org_id: "o2", connection_id: "c2", business_id: "222", ...day },
    ],
  });
  const urls: string[] = [];
  const auths: (string | null)[] = [];
  const fetchFn = (url: string, init?: RequestInit) => {
    urls.push(url);
    auths.push(new Headers(init?.headers).get("Authorization"));
    return url.includes("/111?")
      ? answer(200, { currency: "USD", pricing_analytics: { data: [{ data_points: [{ cost: 0.5 }, { cost: 0.25 }] }] } })
      : answer(400, { error: { code: 100 } });
  };
  const r = await spendReconcile(db, { budgetMs: 10_000, fetchFn });
  assertEquals(r, { checked: 2, saved: 1, failed: 1 });
  assertEquals(calls.find((x) => x.fn === "spend_reconcile_save")?.args,
    { p_org: "o1", p_day: "2026-11-25", p_meta_usd_micro: 750_000 });
  assertEquals(audit, [{ admin_id: null, action: "spend_reconcile_failed", org_id: "o2",
    detail: { day: "2026-11-25", code: "meta_100" } }]);
  assert(urls.every((u) => !u.includes("test-token")));
  assertEquals(auths, ["Bearer test-token", "Bearer test-token"]);
});

Deno.test("wa_health reads each number and saves it; a reading failure is saved as failed", async () => {
  const { db, calls } = fakeDb({
    wa_health_targets: [
      { connection_id: "c1", org_id: "o1", phone_number_id: "900000000000195" },
      { connection_id: "c2", org_id: "o2", phone_number_id: "900000000000196" },
    ],
  });
  const fetchFn = (url: string) =>
    url.includes("900000000000195")
      ? answer(200, { quality_rating: "GREEN", status: "CONNECTED" })
      : answer(400, { error: { code: 190 } });
  const r = await waHealth(db, { budgetMs: 10_000, fetchFn, sleep: () => Promise.resolve() });
  assertEquals(r, { checked: 2, saved: 1, failed: 1 });
  const saves = calls.filter((x) => x.fn === "wa_health_save").map((x) => x.args?.p_reading as Record<string, unknown>);
  assertEquals(saves[0].quality_raw, "GREEN");
  assertEquals(saves[1], { code: "token_expired", source: "poll" });
});

Deno.test("a database failure reading the targets is the step's error, not the night's", async () => {
  const db: NightDb = {
    rpc: () => Promise.resolve({ data: null, error: { message: "boom" } }),
    from: () => ({ insert: () => Promise.resolve({}) }),
  };
  const r = await runNightly([
    { name: "spend_reconcile", capMs: 20_000, run: (b) => spendReconcile(db, { budgetMs: b }) },
    { name: "wa_health", capMs: 20_000, run: (b) => waHealth(db, { budgetMs: b }) },
    { name: "after", capMs: 20_000, run: () => Promise.resolve("ran") },
  ], { budgetMs: 130_000 });
  assertEquals(r.steps.map((s) => s.error ?? s.result), ["server_error", "server_error", "ran"]);
});
