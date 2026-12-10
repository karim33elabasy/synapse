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
