// Spec 026 gaps in the Worker: the in-editor photo search (Arabic → English terms, starter-photo references, the
// "no people" filter, caching, per-site limit and the platform cool-down), Unsplash download tracking, and the next
// free slot of each doctor. Run: `node --test sites/worker/gaps.test.ts` (Node 22, type stripping). No network.
import { test } from "node:test";
import assert from "node:assert/strict";
import { photoSearch, photoUse, searchInput, siteOver, toEnglish, toStock } from "./photos.ts";
import { firstFree, nextAnswer } from "./guards.ts";
import { isStock } from "../src/stock.ts";

const cache = new Map<string, Response>();
(globalThis as unknown as { caches: unknown }).caches = {
  default: {
    match: async (r: Request) => cache.get(r.url)?.clone(),
    put: async (r: Request, res: Response) => void cache.set(r.url, res),
  },
};

const raw = (id: string, alt: string) => ({
  id, width: 4000, height: 6000, alt_description: alt, color: "#e0d8cc",
  urls: { raw: `https://images.unsplash.com/photo-1600000000000-${id}?ixid=abc` },
  links: { html: `https://unsplash.com/photos/${id}` },
  user: { name: "Jane <Doe>", links: { html: "https://unsplash.com/@jane" } },
});

test("photo search: Arabic clinic words become English terms; input is normalised", () => {
  assert.equal(toEnglish("عيادة أسنان"), "clinic dental");
  assert.equal(toEnglish("كرسي الأسنان الأبيض"), "chair dental white");
  assert.equal(toEnglish("dental chair"), "dental chair");
  assert.equal(toEnglish("<script>"), "script");
  assert.equal(toEnglish("كلمة"), "");
  assert.equal(searchInput(new URLSearchParams("q=")), null);
  const s = searchInput(new URLSearchParams("q=استقبال&orientation=bogus&page=99"))!;
  assert.deepEqual([s.en, s.orientation, s.page, s.people], ["reception", null, 10, false]);
});

test("photo search: results are strict starter-photo references with credit; people are flagged", () => {
  const a = toStock(raw("AbCdEf12", "white dental chair in a bright room"))!;
  const { thumb, color, alt, ...st } = a;
  assert.ok(isStock(st), JSON.stringify(st));
  assert.equal(st.url, "https://images.unsplash.com/photo-1600000000000-AbCdEf12");
  assert.equal(st.author, "Jane Doe");
  assert.equal(st.people, false);
  assert.ok(thumb.startsWith(st.url + "?w=400") && color === "#e0d8cc" && alt.includes("dental chair"));
  assert.equal(toStock(raw("XyZ98765", "a smiling woman at the dentist"))!.people, true);
  assert.equal(toStock({ ...raw("bad", "x"), id: "../../x" }), null);
  assert.equal(toStock({ ...raw("AbCdEf13", "x"), urls: { raw: "https://evil.example/photo-1" } }), null);
});

test("photo search: cached per query, no people by default, key never leaves the Worker, cool-down → try_later", async () => {
  cache.clear();
  const calls: string[] = [];
  let left = "40";
  const fetcher = (async (url: string, init?: RequestInit) => {
    calls.push(url + " " + JSON.stringify(init?.headers ?? {}));
    return new Response(JSON.stringify({ total_pages: 3, results: [raw("AbCdEf12", "dental chair"), raw("XyZ98765", "portrait of a doctor")] }),
      { headers: { "x-ratelimit-remaining": left } });
  }) as unknown as typeof fetch;
  const env = { UNSPLASH_ACCESS_KEY: "test-key" };
  const pend: Promise<unknown>[] = [];
  const wait = (p: Promise<unknown>) => void pend.push(p);
  const r1 = await photoSearch(env, "a.example", new URLSearchParams("q=كرسي أسنان"), wait, fetcher);
  await Promise.all(pend);
  assert.equal(r1.status, 200);
  const res1 = r1.data.results as { id: string }[];
  assert.deepEqual(res1.map((x) => x.id), ["AbCdEf12"]);
  assert.equal(r1.data.hidden, 1);
  assert.ok(calls[0].startsWith("https://api.unsplash.com/search/photos?query=chair+dental") && calls[0].includes("Client-ID test-key"));
  assert.ok(!JSON.stringify(r1.data).includes("test-key"));
  // Same query again (and with people): from the cache, no second call.
  const r2 = await photoSearch(env, "a.example", new URLSearchParams("q=كرسي أسنان&people=1"), wait, fetcher);
  assert.equal(calls.length, 1);
  assert.equal((r2.data.results as unknown[]).length, 2);
  // The hour nearly used up: the answer still comes, then every new query waits («جرّب بعد شوية»).
  left = "1";
  await photoSearch(env, "a.example", new URLSearchParams("q=reception"), wait, fetcher);
  await Promise.all(pend);
  const r3 = await photoSearch(env, "a.example", new URLSearchParams("q=waiting room"), wait, fetcher);
  assert.deepEqual([r3.status, r3.data.code], [429, "try_later"]);
  assert.equal(calls.length, 2);
  // No key configured → photos_off.
  assert.equal((await photoSearch({}, "a.example", new URLSearchParams("q=x-ray"), wait, fetcher)).data.code, "photos_off");
});

test("photo search: each site has 20 searches per 10 minutes", () => {
  const t = 1_000_000;
  for (let i = 0; i < 20; i++) assert.equal(siteOver("b.example", t + i), false);
  assert.equal(siteOver("b.example", t + 21), true);
  assert.equal(siteOver("c.example", t + 21), false);
  assert.equal(siteOver("b.example", t + 11 * 60_000), false);
});

test("photo use: Unsplash download tracking for a valid id only", async () => {
  cache.clear();
  const calls: string[] = [];
  const fetcher = (async (url: string) => (calls.push(url), new Response("{}"))) as unknown as typeof fetch;
  assert.equal((await photoUse({ UNSPLASH_ACCESS_KEY: "k" }, "../x", fetcher)).status, 400);
  const r = await photoUse({ UNSPLASH_ACCESS_KEY: "k" }, "AbCdEf12", fetcher);
  assert.deepEqual(r.data, { ok: true, tracked: true });
  assert.deepEqual(calls, ["https://api.unsplash.com/photos/AbCdEf12/download"]);
});

test("next free slot: first time, else first period, else the day; earliest of all", () => {
  assert.equal(firstFree(null), null);
  assert.equal(firstFree({ ok: true, days: [] }), null);
  assert.deepEqual(firstFree({ ok: true, days: [{ date: "2026-12-04", times: [] }, { date: "2026-12-05", times: ["10:30:00", "11:00"] }] }), { day: "2026-12-05", time: "10:30" });
  assert.deepEqual(firstFree({ ok: true, days: [{ date: "2026-12-04", periods: [{ id: "p", starts: "17:00", ends: "21:00" }] }] }), { day: "2026-12-04", time: "17:00" });
  assert.deepEqual(firstFree({ ok: true, days: [{ date: "2026-12-06" }] }), { day: "2026-12-06" });
  const a = nextAnswer([["d1", { day: "2026-12-05", time: "10:30" }], ["d2", null], ["d3", { day: "2026-12-05", time: "09:00" }]]);
  assert.deepEqual(a, { ok: true, doctors: { d1: { day: "2026-12-05", time: "10:30" }, d3: { day: "2026-12-05", time: "09:00" } }, any: { day: "2026-12-05", time: "09:00" } });
});
