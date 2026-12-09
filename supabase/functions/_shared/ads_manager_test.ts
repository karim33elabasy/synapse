// Tests of the owner's Meta ads actions (specs/029): `deno test supabase/functions/_shared/ads_manager_test.ts`.
// A fake transport answers every call: nothing reaches Meta.
import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  accountProblem,
  budgetCheck,
  budgetToMinor,
  checkOwnerAccess,
  leadFacts,
  listAccounts,
  pollLeads,
  readStructure,
  setDailyBudget,
  setStatus,
  tokenFacts,
} from "./ads_manager.ts";
import type { MetaAnswer, MetaTransport } from "./meta_ads.ts";

type Call = { method: string; path: string; body?: Record<string, unknown>; params?: Record<string, string> };

function fake(routes: Record<string, unknown | ((c: Call) => unknown)>, calls: Call[] = []): MetaTransport {
  const answer = (c: Call): MetaAnswer => {
    calls.push(c);
    const r = routes[`${c.method} ${c.path}`];
    const body = typeof r === "function" ? (r as (c: Call) => unknown)(c) : r;
    if (body === undefined) {
      return { status: 400, body: { error: { code: 100, error_subcode: 33, message: "x" } }, headers: {} };
    }
    const b = body as Record<string, unknown>;
    return { status: b.error ? 400 : 200, body: b, headers: {} };
  };
  return {
    kind: "live",
    get: (path, params) => Promise.resolve(answer({ method: "GET", path, params })),
    next: (url) => Promise.resolve(answer({ method: "GET", path: url })),
    post: (path, body) => Promise.resolve(answer({ method: "POST", path, body })),
  };
}

const debug = (scopes: string[]) => ({ data: { is_valid: true, scopes, expires_at: 1800000000 } });

Deno.test("tokenFacts: scopes decide what the owner can do", async () => {
  const read = await tokenFacts(fake({ "GET debug_token": debug(["ads_read"]) }));
  assert(read.ok && read.canRead && !read.canManage && !read.canEvents && !read.canLeads);
  const manage = await tokenFacts(fake({ "GET debug_token": debug(["ads_management", "leads_retrieval"]) }));
  assert(manage.ok && manage.canRead && manage.canManage && manage.canLeads);
  const gone = await tokenFacts(fake({ "GET debug_token": { error: { code: 190, error_subcode: 463 } } }));
  assertEquals(gone, { ok: false, code: "token_expired" });
  const invalid = await tokenFacts(fake({ "GET debug_token": { data: { is_valid: false } } }));
  assertEquals(invalid, { ok: false, code: "token_revoked" });
});

Deno.test("listAccounts: every account with its problem in a plain code", async () => {
  const r = await listAccounts(fake({
    "GET me/adaccounts": {
      data: [
        { account_id: "11", name: "Clinic Cairo", currency: "EGP", timezone_name: "Africa/Cairo", account_status: 1 },
        { account_id: "12", name: "Old", currency: "EGP", timezone_name: "Africa/Cairo", account_status: 2 },
        { account_id: "13", name: "Rupees", currency: "INR", timezone_name: "Asia/Kolkata", account_status: 1 },
        { id: "act_14", name: "", currency: "SAR", account_status: 3 },
        { account_id: "bad" },
      ],
    },
  }));
  assert(r.ok);
  assertEquals(r.accounts.map((a) => [a.meta_account_id, a.problem]), [
    ["11", null], ["12", "account_disabled"], ["13", "unknown_currency"], ["14", "account_unpaid"],
  ]);
  assertEquals(r.accounts[3].name, "14");
  assertEquals(r.accounts[3].timezone_name, "UTC");
  assertEquals(accountProblem(101, "EGP"), "account_closed");
});

Deno.test("checkOwnerAccess: spend needs only ads_read; the dataset is found when it can be", async () => {
  const account = { name: "Clinic", currency: "EGP", timezone_name: "Africa/Cairo", account_status: 1 };
  const readOnly = await checkOwnerAccess(fake({ "GET debug_token": debug(["ads_read"]), "GET act_11": account }), ["11"], null);
  assert(readOnly.ok);
  assertEquals(readOnly.dataset, null);
  assertEquals(readOnly.canManage, false);
  assertEquals(readOnly.accounts[0].meta_account_id, "11");

  const withPixel = await checkOwnerAccess(fake({
    "GET debug_token": debug(["ads_management"]), "GET act_11": account,
    "GET act_11/adspixels": { data: [{ id: "777", name: "Clinic pixel" }] },
  }), ["11"], null);
  assert(withPixel.ok);
  assertEquals(withPixel.dataset, { id: "777", name: "Clinic pixel" });

  const noScope = await checkOwnerAccess(fake({ "GET debug_token": debug(["pages_show_list"]) }), ["11"], null);
  assertEquals(noScope, { ok: false, code: "no_ads_read" });
  const notMine = await checkOwnerAccess(fake({ "GET debug_token": debug(["ads_read"]) }), ["99"], null);
  assertEquals(notMine, { ok: false, code: "account_not_assigned" });
});

Deno.test("readStructure: campaigns and ad sets with status and daily budget in minor units", async () => {
  const r = await readStructure(fake({
    "GET act_11/campaigns": {
      data: [
        { id: "1", name: "Whitening", status: "ACTIVE", effective_status: "ACTIVE", daily_budget: "30000" },
        { id: "2", name: "Implants", status: "PAUSED", effective_status: "PAUSED", lifetime_budget: "900000" },
      ],
    },
    "GET act_11/adsets": {
      data: [
        { id: "5", name: "Cairo", status: "ACTIVE", effective_status: "CAMPAIGN_PAUSED", campaign_id: "2", daily_budget: "0" },
        { id: "6", name: "orphan", status: "ACTIVE" },
      ],
    },
  }), "11", "EGP");
  assert(r.ok);
  assertEquals(r.nodes.length, 3);
  assertEquals(r.nodes[0].daily_budget_minor, 30000);
  assertEquals(r.nodes[1].daily_budget_minor, null);
  assertEquals(r.nodes[1].has_lifetime_budget, true);
  assertEquals(r.nodes[2].effective_status, "CAMPAIGN_PAUSED");
  assertEquals(r.nodes[2].parent_meta_id, "2");
  assertEquals(budgetToMinor("500", "KWD"), null);
  assertEquals(budgetToMinor("500", "JPY"), 500);
});

Deno.test("setStatus and setDailyBudget: one field each, refusals as codes", async () => {
  const calls: Call[] = [];
  const t = fake({ "POST 1": { success: true }, "POST 2": { error: { code: 200, message: "no permission" } } }, calls);
  assertEquals(await setStatus(t, "1", false), { ok: true });
  assertEquals(calls[0].body, { status: "PAUSED" });
  assertEquals(await setStatus(t, "1", true), { ok: true });
  assertEquals(calls[1].body, { status: "ACTIVE" });
  assertEquals(await setStatus(t, "2", false), { ok: false, code: "no_ads_manage" });
  assertEquals(await setStatus(t, "x", false), { ok: false, code: "invalid_input" });
  assertEquals(await setDailyBudget(t, "1", 45000), { ok: true });
  assertEquals(calls.at(-1)!.body, { daily_budget: "45000" });
  assertEquals(await setDailyBudget(t, "1", 0), { ok: false, code: "invalid_input" });
});

Deno.test("budgetCheck: only a modest change of an existing daily budget is made from the app", () => {
  assertEquals(budgetCheck(30000, 45000, "EGP"), null);
  assertEquals(budgetCheck(30000, 90000, "EGP"), null);
  assertEquals(budgetCheck(30000, 90001, "EGP"), "budget_too_big");
  assertEquals(budgetCheck(30000, 30000, "EGP"), "same_budget");
  assertEquals(budgetCheck(null, 30000, "EGP"), "no_daily_budget");
  assertEquals(budgetCheck(30000, 0, "EGP"), "invalid_input");
  assertEquals(budgetCheck(30000, 40000, "KWD"), "budget_currency");
});

Deno.test("leadFacts: name, phone and the other answers; no email kept", () => {
  const l = leadFacts({
    id: "900", form_id: "55", ad_id: "120000000000101", created_time: "2026-12-01T10:00:00+0000",
    field_data: [
      { name: "full_name", values: ["Mona Ali"] },
      { name: "phone_number", values: ["+201001234567"] },
      { name: "email", values: ["m@example.com"] },
      { name: "best_time", values: ["evening"] },
    ],
  }, "Whitening offer");
  assertEquals(l, {
    leadgen_id: "900", form_id: "55", form_name: "Whitening offer", ad_id: "120000000000101",
    created_time: "2026-12-01T10:00:00+0000", name: "Mona Ali", phone: "+201001234567", note: "best_time: evening",
  });
  const split = leadFacts({ id: "901", field_data: [
    { name: "first_name", values: ["Omar"] }, { name: "last_name", values: ["Said"] },
    { name: "custom", values: ["01001234567"] },
  ] });
  assertEquals([split?.name, split?.phone, split?.ad_id], ["Omar Said", "01001234567", null]);
  assertEquals(leadFacts({ id: "x" }), null);
});

Deno.test("pollLeads: active forms only, leads after the given moment", async () => {
  const calls: Call[] = [];
  const r = await pollLeads(fake({
    "GET 42/leadgen_forms": { data: [{ id: "55", name: "Offer", status: "ACTIVE" }, { id: "56", status: "ARCHIVED" }] },
    "GET 55/leads": { data: [{ id: "900", field_data: [{ name: "phone_number", values: ["+201001234567"] }] }] },
  }, calls), "42", 1700000000);
  assert(r.ok);
  assertEquals(r.forms, 1);
  assertEquals(r.leads.map((l) => [l.leadgen_id, l.form_id, l.form_name]), [["900", "55", "Offer"]]);
  assert(String(calls[1].params?.filtering).includes("1700000000"));
  const refused = await pollLeads(fake({ "GET 42/leadgen_forms": { error: { code: 190 } } }), "42", 0);
  assertEquals(refused, { ok: false, code: "token_revoked" });
});
