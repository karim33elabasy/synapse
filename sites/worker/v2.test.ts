// Builder v2 in the Worker (spec 025): the separate code origin for custom code, the self-hosted fonts and the
// per-page frame-src from the publish metadata. Run: `node --test sites/worker/v2.test.ts` (Node 22, type stripping).
// The Worker runs against in-memory R2 / KV / Cache stubs (no network).
import { test } from "node:test";
import assert from "node:assert/strict";
import { codeLabel, codePath, EDGE_FILE, FONT_FILE, isStaticHost } from "./guards.ts";
import { CODE_SANDBOX, codeDoc, render } from "../src/index.ts";
import worker from "./index.ts";

const files = new Map<string, { body: string; type: string; meta?: Record<string, string>; at: number }>();
const kv = new Map<string, string>();
const cache = new Map<string, Response>();
(globalThis as unknown as { caches: unknown }).caches = {
  default: {
    match: async (r: Request) => cache.get(r.url)?.clone(),
    put: async (r: Request, res: Response) => void cache.set(r.url, res),
  },
};
const env = {
  ROOT_DOMAIN: "bondxtech.com", SUPABASE_URL: "https://example.invalid", SUPABASE_ANON_KEY: "x", TURNSTILE_SITE_KEY: "x",
  SITES_SECRET: "s".repeat(64), TURNSTILE_SECRET: "x", IP_SALT: "x",
  SITES: {
    get: async (k: string) => {
      const f = files.get(k);
      return f ? { body: new Response(f.body).body, uploaded: new Date(f.at), httpMetadata: { contentType: f.type }, customMetadata: f.meta } : null;
    },
    head: async (k: string) => (files.has(k) ? { uploaded: new Date(files.get(k)!.at) } : null),
    put: async () => undefined,
  },
  SITES_KV: { get: async (k: string) => (kv.has(k) ? JSON.parse(kv.get(k)!) : null), put: async () => undefined, delete: async () => undefined },
};
const ctx = { waitUntil: (p: Promise<unknown>) => void p.catch(() => {}) };
const get = (url: string) => worker.fetch(new Request(url), env as never, ctx as never);
const SANDBOX_CSP = /^sandbox allow-scripts allow-forms allow-popups allow-popups-to-escape-sandbox; default-src 'none';/;

// A live site (version 3) with one custom code element and one video page, published through the renderer.
const pages = [
  { slug: "", kind: "home", title: { ar: "الرئيسية" }, draft: { schema: 2, sections: [{ id: "s1", type: "section", children: [{ id: "r1", type: "row", props: { layout: "1" }, children: [{ id: "c1", type: "column", children: [
    { id: "k1", type: "code", props: { title: { ar: "حاسبة" }, html: "<b id=x>calc</b>", js: "document.cookie='a=1'" } },
  ] }] }] }] } },
  { slug: "video", kind: "page", title: { ar: "فيديو" }, draft: { schema: 2, sections: [{ id: "s1", type: "section", children: [{ id: "r1", type: "row", props: { layout: "1" }, children: [{ id: "c1", type: "column", children: [
    { id: "v1", type: "video", props: { provider: "youtube", vid: "dQw4w9WgXcQ" } },
  ] }] }] }] } },
];
const out = render({ subdomain: "nour", default_lang: "ar", extra_langs: [] }, pages as never, { clinic: { name: { ar: "عيادة" } }, branches: [], doctors: [], services: [] },
  { codeBase: "https://nour--code.bondxtech.com/3/" });
for (const f of out) files.set(`sites/nour/3/${f.path}`, { body: f.body, type: f.type, meta: f.frames ? { frames: f.frames.join(",") } : undefined, at: Date.now() });
kv.set("site:nour", JSON.stringify({ v: 3, state: "live", form: "open", langs: ["ar"], at: Date.now() }));

test("code origin: host and path patterns; a clinic label can never be a code host", () => {
  assert.equal(codeLabel("nour--code.bondxtech.com", "bondxtech.com"), "nour");
  assert.equal(codeLabel("nour.bondxtech.com", "bondxtech.com"), null);
  assert.equal(codeLabel("a--b--code.bondxtech.com", "bondxtech.com"), null);
  assert.equal(codeLabel("admin--code.bondxtech.com", "bondxtech.com"), null);
  assert.deepEqual(codePath("/3/index-k1.html"), { version: 3, file: "index-k1.html" });
  assert.equal(codePath("/3/../x.html"), null);
  assert.equal(codePath("/0/index-k1.html"), null);
  assert.ok(FONT_FILE.test("/_fonts/cairo-arabic-700-normal.woff2") && !FONT_FILE.test("/_fonts/../x.woff2"));
  assert.ok(FONT_FILE.test("/_fonts/readex-ar.woff2") && FONT_FILE.test("/_fonts/plex-la-500.woff2") && FONT_FILE.test("/_fonts/instrument-la-italic.woff2"));
  assert.ok(!FONT_FILE.test("/_fonts/readex-ar.woff2/x") && !FONT_FILE.test("/_fonts/..-ar.woff2"));
});

test("code origin serves the live version's code document with its own sandboxing headers", async () => {
  const r = await get("https://nour--code.bondxtech.com/3/index-k1.html");
  assert.equal(r.status, 200);
  const csp = r.headers.get("content-security-policy") ?? "";
  assert.match(csp, SANDBOX_CSP);
  assert.ok(csp.endsWith("frame-ancestors https://nour.bondxtech.com"), csp);
  assert.equal(r.headers.get("x-frame-options"), null, "framable by the site (frame-ancestors decides)");
  assert.equal(r.headers.get("set-cookie"), null);
  assert.equal(r.headers.get("referrer-policy"), "no-referrer");
  assert.match(r.headers.get("x-robots-tag") ?? "", /noindex/);
  assert.ok((await r.text()).includes("<b id=x>calc</b>"));
  assert.equal((await get("https://nour--code.bondxtech.com/2/index-k1.html")).status, 404, "an old version is not served");
  assert.equal((await get("https://nour--code.bondxtech.com/3/index-zz.html")).status, 404);
});

test("the site origin never serves code documents; the page holds only the sandboxed frame", async () => {
  assert.equal((await get("https://nour.bondxtech.com/_code/index-k1.html")).status, 404);
  assert.equal((await get(`https://nour.bondxtech.com/_preview/${"a".repeat(32)}/_code/index-k1.html`)).status, 404);
  const page = await get("https://nour.bondxtech.com/");
  const html = await page.text();
  assert.ok(!html.includes("calc") && !html.includes("document.cookie"), "the owner's code is not in the page");
  assert.ok(html.includes(`sandbox="${CODE_SANDBOX}"`) && !CODE_SANDBOX.includes("allow-same-origin"));
  assert.match(page.headers.get("content-security-policy") ?? "", /frame-src https:\/\/challenges\.cloudflare\.com https:\/\/nour--code\.bondxtech\.com;/);
  const vid = await get("https://nour.bondxtech.com/video/");
  assert.match(vid.headers.get("content-security-policy") ?? "", /frame-src https:\/\/challenges\.cloudflare\.com https:\/\/www\.youtube-nocookie\.com;/);
  // A cached second read keeps the page's frame hosts.
  const again = await get("https://nour.bondxtech.com/video/");
  assert.equal(again.headers.get("x-sites-cache"), "hit");
  assert.match(again.headers.get("content-security-policy") ?? "", /youtube-nocookie/);
});

test("takedown and unpublish close the code origin too", async () => {
  kv.set("site:nour", JSON.stringify({ v: 3, state: "taken_down", form: "open", langs: ["ar"], at: Date.now() }));
  await new Promise((r) => setTimeout(r, 10_100)); // past the 10 s pointer memo of the isolate
  assert.equal((await get("https://nour--code.bondxtech.com/3/index-k1.html")).status, 404);
  kv.set("site:nour", JSON.stringify({ v: 3, state: "live", form: "open", langs: ["ar"], at: Date.now() }));
});

test("the code document itself carries only our height script besides the owner's code", () => {
  const doc = codeDoc({ html: "<p>x</p>", css: "p{}", js: "1" });
  assert.equal((doc.match(/<script>/g) ?? []).length, 2);
  assert.ok(doc.includes('parent.postMessage({syn:"h"'));
});

// The sites-ai bundle (sites/build_schema.mjs): a platform file on the static host only, served byte-exact, immutable.
test("edge bundle: /_edge/ on static.<root> only, exact bytes, text, immutable", async () => {
  const name = "site_ai.0123456789abcdef.js";
  const body = "var __siteAi=(()=>({a:\"\uE000\u0627\"}))();";
  files.set(`platform/edge/${name}`, { body, type: "text/plain; charset=utf-8", at: Date.now() });
  assert.ok(EDGE_FILE.test(`/_edge/${name}`) && !EDGE_FILE.test("/_edge/site_ai.0123.js") && !EDGE_FILE.test(`/_edge/${name}/x`));
  assert.ok(EDGE_FILE.test("/_edge/site_schema.0123456789abcdef.js") && !EDGE_FILE.test("/_edge/site_schema.0123.js"));
  assert.ok(!EDGE_FILE.test("/_edge/../fonts/x.js") && !EDGE_FILE.test("/_edge/other.0123456789abcdef.js"));
  assert.ok(isStaticHost("static.bondxtech.com", "bondxtech.com") && isStaticHost("STATIC.bondxtech.com.", "bondxtech.com"));
  assert.ok(!isStaticHost("static.evil.com", "bondxtech.com") && !isStaticHost("xstatic.bondxtech.com", "bondxtech.com"));
  const r = await get(`https://static.bondxtech.com/_edge/${name}`);
  assert.equal(r.status, 200);
  assert.equal(r.headers.get("content-type"), "text/plain; charset=utf-8");
  assert.equal(r.headers.get("cache-control"), "public, max-age=31536000, immutable");
  assert.equal(r.headers.get("x-content-type-options"), "nosniff");
  assert.deepEqual(new Uint8Array(await r.arrayBuffer()), new TextEncoder().encode(body));
  // Second read from the edge cache: the same bytes.
  assert.equal(await (await get(`https://static.bondxtech.com/_edge/${name}`)).text(), body);
  assert.equal((await get(`https://static.bondxtech.com/_edge/site_ai.ffffffffffffffff.js`)).status, 404);
  assert.equal((await get(`https://elmagd.bondxtech.com/_edge/${name}`)).status, 404);
  assert.equal((await get(`https://static.bondxtech.com/_fonts/readex-ar.woff2`)).status, 404);
  assert.equal((await get(`https://static.bondxtech.com/`)).status, 404);
  const post = await worker.fetch(new Request(`https://static.bondxtech.com/_edge/${name}`, { method: "POST" }), env as never, ctx as never);
  assert.equal(post.status, 404);
});
