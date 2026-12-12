// Infra round in the Worker: the owner's redirects (served before any page), the clinic purge endpoint (auth, only that
// clinic's keys, pagination, idempotent) and custom domains (host → site, unverified hosts never served, the subdomain
// moving to the domain). Run with `npm run test:worker` (Node 22, type stripping). In-memory R2 / KV / Cache; the
// database (sites-public) is faked through `fetch`.
import { test } from "node:test";
import assert from "node:assert/strict";
import { render } from "../src/index.ts";
import worker from "./index.ts";

type Obj = { body: string; type: string; meta?: Record<string, string>; at: number };
const files = new Map<string, Obj>();
const kv = new Map<string, string>();
const cache = new Map<string, Response>();
(globalThis as unknown as { caches: unknown }).caches = {
  default: {
    match: async (r: Request) => cache.get(r.url)?.clone(),
    put: async (r: Request, res: Response) => void cache.set(r.url, res),
    delete: async (r: Request) => cache.delete(r.url),
  },
};
const env = {
  ROOT_DOMAIN: "bondxtech.com", SUPABASE_URL: "https://example.invalid", SUPABASE_ANON_KEY: "x", TURNSTILE_SITE_KEY: "x",
  SITES_SECRET: "s".repeat(64), TURNSTILE_SECRET: "x", IP_SALT: "x", PURGE_SECRET: "p".repeat(64),
  SITES: {
    get: async (k: string) => {
      const f = files.get(k);
      return f ? { body: new Response(f.body).body, uploaded: new Date(f.at), httpMetadata: { contentType: f.type }, customMetadata: f.meta } : null;
    },
    head: async (k: string) => (files.has(k) ? { uploaded: new Date(files.get(k)!.at) } : null),
    put: async (k: string, v: string) => void files.set(k, { body: String(v), type: "text/plain", at: Date.now() }),
    delete: async (k: string | string[]) => { for (const x of Array.isArray(k) ? k : [k]) files.delete(x); },
    // R2 list: prefix, delimiter, cursor (the index of the next key), limit (the test uses small pages).
    list: async (o: { prefix?: string; delimiter?: string; cursor?: string; limit?: number }) => {
      const all = [...files.keys()].filter((k) => k.startsWith(o.prefix ?? "")).sort();
      if (o.delimiter) {
        const pre = [...new Set(all.map((k) => k.slice((o.prefix ?? "").length)).filter((r) => r.includes(o.delimiter!)).map((r) => (o.prefix ?? "") + r.slice(0, r.indexOf(o.delimiter!) + 1)))];
        return { objects: [], delimitedPrefixes: pre, truncated: false };
      }
      const start = Number(o.cursor ?? 0);
      const lim = Math.min(o.limit ?? 1000, 3);
      const page = all.slice(start, start + lim);
      const truncated = start + lim < all.length;
      return { objects: page.map((key) => ({ key })), truncated, cursor: truncated ? String(start + lim) : undefined, delimitedPrefixes: [] };
    },
  },
  SITES_KV: {
    get: async (k: string) => (kv.has(k) ? JSON.parse(kv.get(k)!) : null),
    put: async (k: string, v: string) => void kv.set(k, v),
    delete: async (k: string) => void kv.delete(k),
  },
};
const ctx = { waitUntil: (p: Promise<unknown>) => void p.catch(() => {}) };
const get = (url: string, init?: RequestInit) => worker.fetch(new Request(url, init), env as never, ctx as never);

// The fake database: sites-public actions the Worker calls.
const ORG = "11111111-1111-4111-8111-111111111111";
const OTHER = "22222222-2222-4222-8222-222222222222";
const sp: { action: string; body: Record<string, unknown> }[] = [];
let domains: Record<string, { label: string; status: string } | null> = {};
let doneRows: Record<string, unknown>[] = [];
globalThis.fetch = (async (input: string | URL | Request, init?: RequestInit) => {
  const u = String(input instanceof Request ? input.url : input);
  if (!u.endsWith("/functions/v1/sites-public")) return new Response("{}", { status: 404 });
  if (new Headers(init?.headers).get("x-sites-secret") !== env.SITES_SECRET) return new Response("{}", { status: 404 });
  const body = JSON.parse(String(init?.body ?? "{}"));
  sp.push({ action: body.action, body });
  const ok = (d: unknown) => new Response(JSON.stringify(d), { status: 200 });
  if (body.action === "resolve") {
    const label = String(body.host).split(".")[0];
    if (label === "nour") return ok({ site: { slug: "nour", state: "live", live_version: 3, form: "open", langs: ["ar"], ab: {}, ...(cd ? { cd } : {}) } });
    return ok({ site: null });
  }
  if (body.action === "domain") return ok({ site: domains[String(body.host)] ?? null });
  if (body.action === "purge_plan") {
    if (body.clinic_id === ORG) return ok({ plan: { clinic_id: ORG, clinic: true, labels: ["gone"], hosts: ["www.gone-clinic.com"] } });
    return ok({ plan: null });
  }
  if (body.action === "purge_done") { doneRows.push(body); return ok({ ok: true }); }
  if (body.action === "purge_pending") return ok({ clinics: [ORG] });
  if (body.action === "worker_token") return ok({ ok: body.token === "a".repeat(64) });
  if (body.action === "known") {
    return ok({ orgs: (body.orgs as string[]).filter((o) => o === OTHER), labels: (body.labels as string[]).filter((l) => l === "nour") });
  }
  return ok({});
}) as typeof fetch;
let cd: string | null = null;

// A live site (version 3) with a page "offers" and redirects in the home page settings.
const pages = [
  { slug: "", kind: "home", title: { ar: "الرئيسية" }, draft: { schema: 2, sections: [], page: { redirects: [
    { from: "/offer-may", to: "/offers/", code: 301 }, { from: "/fb", to: "https://facebook.com/nour", code: 302 },
    { from: "/offers", to: "/nowhere/", code: 301 },
  ] } } },
  { slug: "offers", kind: "page", title: { ar: "عروض" }, draft: { schema: 2, sections: [] } },
];
const out = render({ subdomain: "nour", default_lang: "ar", extra_langs: [] }, pages as never, { clinic: { name: { ar: "عيادة" } }, branches: [], doctors: [], services: [] });
for (const f of out) files.set(`sites/nour/3/${f.path}`, { body: f.body, type: f.type, at: Date.now() });
kv.set("site:nour", JSON.stringify({ v: 3, state: "live", form: "open", langs: ["ar"], at: Date.now() }));

test("redirects: served before the page, query kept, 301 cached an hour, 302 not cached", async () => {
  const r = await get("https://nour.bondxtech.com/offer-may?utm_source=fb");
  assert.equal(r.status, 301);
  assert.equal(r.headers.get("location"), "/offers/?utm_source=fb");
  assert.match(r.headers.get("cache-control")!, /max-age=3600/);
  const f = await get("https://nour.bondxtech.com/fb/");
  assert.equal(f.status, 302);
  assert.equal(f.headers.get("location"), "https://facebook.com/nour");
  assert.match(f.headers.get("cache-control")!, /no-store/);
  // A rule on an existing page's address wins (the owner was warned before publishing).
  const o = await get("https://nour.bondxtech.com/offers/");
  assert.equal(o.status, 301);
  // No rule: the page as before; the table itself is never served.
  assert.equal((await get("https://nour.bondxtech.com/")).status, 200);
  assert.equal((await get("https://nour.bondxtech.com/_redirects.json")).status, 404);
  // System paths are never redirected.
  assert.notEqual((await get("https://nour.bondxtech.com/_api/state")).status, 301);
});

// ------------------------------------------------------------------------------------------------ purge
const purge = (body: unknown, auth: string | null = `Bearer ${env.PURGE_SECRET}`, host = "static.bondxtech.com") =>
  get(`https://${host}/_internal/purge`, { method: "POST", headers: auth ? { authorization: auth } : {}, body: JSON.stringify(body) });

test("purge: the secret is required (none, wrong, other host); nothing is touched", async () => {
  files.set(`clinic/${ORG}/logo.png`, { body: "x", type: "image/png", at: 1 });
  assert.equal((await purge({ clinic_id: ORG }, null)).status, 401);
  assert.equal((await purge({ clinic_id: ORG }, "Bearer " + "q".repeat(64))).status, 401);
  assert.equal((await purge({ clinic_id: ORG }, `Bearer ${env.SITES_SECRET}`)).status, 401);
  // On a clinic's own host the route does not exist.
  assert.equal((await purge({ clinic_id: ORG }, undefined, "nour.bondxtech.com")).status, 404);
  assert.equal((await purge({ clinic_id: "nope" })).status, 400);
  // platform-admin's 5-minute token: accepted when the database knows it, refused otherwise.
  assert.equal((await purge({ clinic_id: "nope" }, "Bearer " + "a".repeat(64))).status, 400);
  assert.equal((await purge({ clinic_id: ORG }, "Bearer " + "b".repeat(64))).status, 401);
  assert.ok(files.has(`clinic/${ORG}/logo.png`));
  // Without a configured secret the routes stay shut.
  const saved = env.PURGE_SECRET;
  (env as { PURGE_SECRET?: string }).PURGE_SECRET = undefined;
  assert.equal((await purge({ clinic_id: ORG }, "Bearer undefined")).status, 401);
  (env as { PURGE_SECRET?: string }).PURGE_SECRET = saved;
});

test("purge: only the clinic's own keys go (clinic files, its site and media, KV), page by page, and a repeat is harmless", async () => {
  for (let i = 0; i < 8; i++) files.set(`clinic/${ORG}/expenses/${i}.jpg`, { body: "x", type: "image/jpeg", at: 1 });
  for (let i = 0; i < 4; i++) files.set(`sites/gone/1/p${i}.html`, { body: "x", type: "text/html", at: 1 });
  files.set("media/gone/a.webp", { body: "x", type: "image/webp", at: 1 });
  files.set(`clinic/${OTHER}/logo.png`, { body: "x", type: "image/png", at: 1 });
  files.set("sites/gonex/1/index.html", { body: "x", type: "text/html", at: 1 });
  kv.set("site:gone", "{}");
  kv.set("host:www.gone-clinic.com", "{}");
  doneRows = [];
  const r = await purge({ clinic_id: ORG });
  assert.equal(r.status, 200);
  const out = await r.json();
  assert.equal(out.complete, true);
  assert.deepEqual(out.deleted, { clinic: 9, sites: 4, media: 1 }); // 8 + the logo; list pages of 3 keys in this stub
  assert.equal(out.kv, 2);
  assert.ok(![...files.keys()].some((k) => k.startsWith(`clinic/${ORG}/`) || k.startsWith("sites/gone/") || k.startsWith("media/gone/")));
  assert.ok(files.has(`clinic/${OTHER}/logo.png`) && files.has("sites/gonex/1/index.html") && files.has("sites/nour/3/index.html"));
  assert.ok(!kv.has("site:gone") && !kv.has("host:www.gone-clinic.com") && kv.has("site:nour"));
  assert.equal(doneRows.length, 1);
  assert.equal(doneRows[0].error, null);
  // Again: nothing left, still fine.
  const again = await (await purge({ clinic_id: ORG })).json();
  assert.deepEqual(again.deleted, { clinic: 0, sites: 0, media: 0 });
  // A clinic the database has no plan for: nothing happens.
  const none = await (await purge({ clinic_id: OTHER })).json();
  assert.equal(none.nothing, true);
  assert.ok(files.has(`clinic/${OTHER}/logo.png`));
});

test("orphans: prefixes with no clinic or no site are listed; live ones are not", async () => {
  files.set("clinic/33333333-3333-4333-8333-333333333333/logo.png", { body: "x", type: "image/png", at: 1 });
  files.set("media/lost/a.webp", { body: "x", type: "image/webp", at: 1 });
  const r = await get("https://static.bondxtech.com/_internal/orphans", { method: "POST", headers: { authorization: `Bearer ${env.PURGE_SECRET}` }, body: "{}" });
  assert.equal(r.status, 200);
  const o = await r.json();
  assert.deepEqual(o.clinic, ["33333333-3333-4333-8333-333333333333"]);
  assert.deepEqual(o.sites, ["gonex"]);
  assert.deepEqual(o.media, ["lost"]);
  assert.equal((await get("https://static.bondxtech.com/_internal/orphans", { method: "POST", body: "{}" })).status, 401);
});

// ------------------------------------------------------------------------------------------------ custom domains
test("custom domain: an unknown or unverified host serves nothing; an active one serves the clinic's site", async () => {
  domains = { "www.pending-clinic.com": null };
  assert.equal((await get("https://www.pending-clinic.com/")).status, 404);
  assert.equal((await get("https://10.0.0.1/")).status, 404);
  domains = { "www.nour-clinic.com": { label: "nour", host: "www.nour-clinic.com" } as never, "nour-clinic.com": { label: "nour", host: "www.nour-clinic.com", to: "www.nour-clinic.com" } as never };
  const r = await get("https://www.nour-clinic.com/");
  assert.equal(r.status, 200);
  assert.match(await r.text(), /<html/);
  // The partner (apex) answers 301 to the domain, path and query kept.
  const a = await get("https://nour-clinic.com/offers/?x=1");
  assert.equal(a.status, 301);
  assert.equal(a.headers.get("location"), "https://www.nour-clinic.com/offers/?x=1");
  // Redirects work on the domain too; the editor and previews do not exist there.
  assert.equal((await get("https://www.nour-clinic.com/offer-may")).status, 301);
  assert.equal((await get("https://www.nour-clinic.com/_editor/")).status, 404);
  assert.equal((await get("https://www.nour-clinic.com/_admin/pages")).status, 404);
  assert.equal((await get("https://www.nour-clinic.com/_preview/" + "a".repeat(32) + "/")).status, 404);
  // The form accepts the domain as its origin (and refuses the subdomain's origin there).
  const form = (origin: string) => get("https://www.nour-clinic.com/_api/form", { method: "POST", headers: { "content-type": "application/json", origin }, body: "{}" });
  assert.notEqual((await form("https://www.nour-clinic.com")).status, 403);
  assert.equal((await form("https://nour.bondxtech.com")).status, 403);
  // sites-public is always asked with the site's own subdomain (SQL resolves the clinic from it).
  assert.ok(sp.filter((x) => x.action === "resolve").every((x) => String(x.body.host).endsWith(".bondxtech.com")));
});

test("custom domain: once active (owner toggle on) the subdomain's pages answer 301 to it", async () => {
  cd = "www.nour-clinic.com";
  kv.set("site:nour", JSON.stringify({ v: 3, state: "live", form: "open", langs: ["ar"], cd, at: Date.now() }));
  await new Promise((r) => setTimeout(r, 10_050)); // the isolate memo of the pointer (10 s)
  const r = await get("https://nour.bondxtech.com/offers/?utm_source=x");
  assert.equal(r.status, 301);
  assert.equal(r.headers.get("location"), "https://www.nour-clinic.com/offers/?utm_source=x");
  // The editor, the API and media stay on the subdomain.
  assert.notEqual((await get("https://nour.bondxtech.com/_api/state")).status, 301);
  cd = null;
});

test("custom domain panel: editor session only (no cookie → 401)", async () => {
  assert.equal((await get("https://nour.bondxtech.com/_admin/domain")).status, 401);
  assert.equal((await get("https://nour.bondxtech.com/_admin/domain/check", { method: "POST" })).status, 401);
});

test("site-chat knowledge files: stored under their own prefix, only with the token, only that key shape", async () => {
  const id = "11111111-2222-4333-8444-555555555555";
  const key = `platform/site-chat-knowledge/${id}/menu.txt`;
  const u = (p: string) => `https://static.bondxtech.com/_internal/kb/${p}?key=${encodeURIComponent(key)}`;
  const auth = { authorization: `Bearer ${env.PURGE_SECRET}` };
  assert.equal((await get(u("put"), { method: "POST", body: "hello", headers: { "x-content-type": "text/plain" } })).status, 401);
  assert.equal((await get(u("put"), { method: "POST", body: "hello", headers: { ...auth, "x-content-type": "image/png" } })).status, 400);
  const bad = `https://static.bondxtech.com/_internal/kb/put?key=${encodeURIComponent("clinic/x/menu.txt")}`;
  assert.equal((await get(bad, { method: "POST", body: "hello", headers: { ...auth, "x-content-type": "text/plain" } })).status, 400);
  assert.equal((await get(u("put"), { method: "POST", body: "hello", headers: { ...auth, "x-content-type": "text/plain" } })).status, 200);
  assert.ok(files.has(key));
  assert.equal((await get(u("delete"), { method: "POST", headers: auth })).status, 200);
  assert.ok(!files.has(key));
});

// QA2 F37/F38: the web build (https://app.bondxtech.com) drives the admin API from a browser, so the Worker must answer the
// CORS preflight for exactly the app origin and refuse any other browser origin (the desktop app sends no Origin).
test("admin API: CORS preflight and origin gate for the app origin (wrangler.toml ADMIN_ORIGINS)", async () => {
  const { readFileSync } = await import("node:fs");
  const toml = readFileSync(new URL("./wrangler.toml", import.meta.url), "utf8");
  const m = /^ADMIN_ORIGINS\s*=\s*"([^"]*)"/m.exec(toml);
  assert.ok(m, "ADMIN_ORIGINS is set in wrangler.toml");
  assert.deepEqual(m![1].split(",").map((s) => s.trim()).filter(Boolean), ["https://app.bondxtech.com"]);
  const e2 = { ...env, ADMIN_ORIGINS: m![1] };
  const call = (path: string, init: RequestInit) => worker.fetch(new Request(`https://nour.bondxtech.com${path}`, init), e2 as never, ctx as never);
  for (const p of ["preview", "publish", "rollback", "unpublish", "editor-session"]) {
    const pre = await call(`/_admin/${p}`, { method: "OPTIONS", headers: { origin: "https://app.bondxtech.com", "access-control-request-method": "POST", "access-control-request-headers": "authorization, content-type" } });
    assert.equal(pre.status, 204, p);
    assert.equal(pre.headers.get("access-control-allow-origin"), "https://app.bondxtech.com", p);
    assert.match(pre.headers.get("access-control-allow-headers") ?? "", /authorization/i, p);
    assert.match(pre.headers.get("access-control-allow-methods") ?? "", /POST/, p);
    // A POST from the app origin passes the origin gate (no token: 401, not 403) and carries the CORS header.
    const post = await call(`/_admin/${p}`, { method: "POST", headers: { origin: "https://app.bondxtech.com", "content-type": "application/json" }, body: "{}" });
    assert.equal(post.status, 401, p);
    assert.equal(post.headers.get("access-control-allow-origin"), "https://app.bondxtech.com", p);
    // Any other browser origin is refused, and its preflight is not answered.
    const evil = await call(`/_admin/${p}`, { method: "POST", headers: { origin: "https://evil.example", "content-type": "application/json" }, body: "{}" });
    assert.equal(evil.status, 403, p);
    const evilPre = await call(`/_admin/${p}`, { method: "OPTIONS", headers: { origin: "https://evil.example", "access-control-request-method": "POST" } });
    assert.equal(evilPre.status, 404, p);
  }
});
