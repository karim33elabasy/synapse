// The platform-admin console on the apex (`https://<root>/admincontrol/`, admin/README.md): served from R2
// `platform/admincontrol/`, apex only, with its own strict headers. Run: `node --test sites/worker/console.test.ts`
// (Node 22, type stripping). In-memory R2 / KV / Cache stubs (no network).
import { test } from "node:test";
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { ADMIN_CONSOLE, CONSOLE_SUPABASE_JS, consoleCsp, consoleFile, inlineScriptHashes, RESERVED, siteLabel } from "./guards.ts";
import worker from "./index.ts";

const SB = "https://cusbnavrvygblecvqlcj.supabase.co";
const INLINE = "window.x = 1;";
const HTML = `<!doctype html><html><head><meta charset="utf-8"><script>${INLINE}</script>` +
  `<script src="${CONSOLE_SUPABASE_JS}"></script><script src="config.js"></script></head><body>console</body></html>`;
const files = new Map<string, string>([
  ["platform/admincontrol/index.html", HTML],
  ["platform/admincontrol/config.js", "window.SYNAPSE_ADMIN_CONFIG = {};"],
  ["platform/admincontrol/tokens.css", ":root{}"],
  ["platform/admincontrol/fonts/Inter-Regular.ttf", "ttf"],
  ["platform/admincontrol/brand/favicon-32.png", "png"],
  ["platform/admincontrol/vendor/hairline/index.js", "export {}"],
  ["platform/admincontrol/vendor/hairline/LICENSE", "MIT"],
  ["platform/admincontrol/README.md", "not served"],
]);
const reads: string[] = [];
const cache = new Map<string, Response>();
(globalThis as unknown as { caches: unknown }).caches = {
  default: { match: async (r: Request) => cache.get(r.url)?.clone(), put: async (r: Request, res: Response) => void cache.set(r.url, res) },
};
const env = {
  ROOT_DOMAIN: "bondxtech.com", SUPABASE_URL: SB, SUPABASE_ANON_KEY: "x", TURNSTILE_SITE_KEY: "x",
  SITES_SECRET: "s".repeat(64), TURNSTILE_SECRET: "x", IP_SALT: "x",
  SITES: {
    get: async (k: string) => {
      reads.push(k);
      const f = files.get(k);
      return f === undefined ? null : { body: new Response(f).body, uploaded: new Date(), httpMetadata: { contentType: "application/octet-stream" } };
    },
    head: async () => null,
    put: async () => undefined,
  },
  SITES_KV: { get: async () => null, put: async () => undefined, delete: async () => undefined },
};
const ctx = { waitUntil: (p: Promise<unknown>) => void p.catch(() => {}) };
const req = (url: string, method = "GET") => worker.fetch(new Request(url, { method }), env as never, ctx as never);
const sha = (s: string) => `'sha256-${createHash("sha256").update(s, "utf8").digest("base64")}'`;

function assertConsoleHeaders(r: Response) {
  const csp = r.headers.get("content-security-policy") ?? "";
  assert.match(csp, /^default-src 'none'; /);
  assert.ok(csp.includes(`connect-src ${SB} wss://cusbnavrvygblecvqlcj.supabase.co;`), csp);
  assert.ok(csp.includes("frame-ancestors 'none'"), csp);
  assert.ok(!/https?:\/\/(?!cusbnavrvygblecvqlcj\.supabase\.co|cdn\.jsdelivr\.net\/npm\/@supabase\/supabase-js@)/.test(csp), csp);
  assert.ok(!csp.includes("unsafe-eval"), csp);
  assert.equal(r.headers.get("x-frame-options"), "DENY");
  assert.equal(r.headers.get("referrer-policy"), "no-referrer");
  assert.equal(r.headers.get("x-robots-tag"), "noindex, nofollow");
  assert.equal(r.headers.get("x-content-type-options"), "nosniff");
}

test("console: the page is served on the apex with strict headers and its inline scripts hashed", async () => {
  const r = await req("https://bondxtech.com/admincontrol/");
  assert.equal(r.status, 200);
  assert.equal(r.headers.get("content-type"), "text/html; charset=utf-8");
  assert.equal(r.headers.get("cache-control"), "no-store, no-transform");
  assertConsoleHeaders(r);
  const csp = r.headers.get("content-security-policy")!;
  assert.ok(csp.includes(`script-src 'self' ${CONSOLE_SUPABASE_JS} ${sha(INLINE)};`), csp);
  assert.equal(await r.text(), HTML);
  const i = await req("https://bondxtech.com/admincontrol/index.html");
  assert.equal(i.status, 200);
  const h = await req("https://BondXTech.com./admincontrol/", "HEAD");
  assert.equal(h.status, 200);
  assert.equal(await h.text(), "");
});

test("console: the bare path redirects to the trailing-slash form (query kept)", async () => {
  const r = await req("https://bondxtech.com/admincontrol?x=1");
  assert.equal(r.status, 301);
  assert.equal(r.headers.get("location"), "/admincontrol/?x=1");
  assertConsoleHeaders(r);
});

test("console: assets get their own content types; only the page and config are never stored", async () => {
  const want: [string, string, string][] = [
    ["config.js", "text/javascript; charset=utf-8", "no-store, no-transform"],
    ["tokens.css", "text/css; charset=utf-8", "public, max-age=300, no-transform"],
    ["fonts/Inter-Regular.ttf", "font/ttf", "public, max-age=300, no-transform"],
    ["brand/favicon-32.png", "image/png", "public, max-age=300, no-transform"],
    ["vendor/hairline/index.js", "text/javascript; charset=utf-8", "public, max-age=300, no-transform"],
    ["vendor/hairline/LICENSE", "text/plain; charset=utf-8", "public, max-age=300, no-transform"],
  ];
  for (const [file, type, cc] of want) {
    const r = await req(`https://bondxtech.com/admincontrol/${file}`);
    assert.equal(r.status, 200, file);
    assert.equal(r.headers.get("content-type"), type, file);
    assert.equal(r.headers.get("cache-control"), cc, file);
    assertConsoleHeaders(r);
  }
});

test("console: anything else under the prefix is 404 (missing, other types, dot files, traversal, methods)", async () => {
  for (const p of ["/admincontrol/nope.js", "/admincontrol/README.md", "/admincontrol/.env", "/admincontrol/a/b/c/d.js",
    "/admincontrol/%2e%2e/x.js", "/admincontrol/fonts/", "/admincontrol//index.html", "/admincontrol/a.b.js"]) {
    const r = await req("https://bondxtech.com" + p);
    assert.equal(r.status, 404, p);
    // `%2e%2e` is resolved by the URL parser before the Worker sees it (then it is outside the prefix).
    if (new URL("https://bondxtech.com" + p).pathname.startsWith("/admincontrol/")) assertConsoleHeaders(r);
  }
  reads.length = 0;
  assert.equal((await req("https://bondxtech.com/admincontrol/", "POST")).status, 404);
  assert.equal((await req("https://bondxtech.com/admincontrol/x.js", "DELETE")).status, 404);
  assert.deepEqual(reads, []);
  // A neighbour of the prefix (caught by the route `bondxtech.com/admincontrol*`) goes on to the apex's origin untouched.
  const real = globalThis.fetch;
  const passed: string[] = [];
  globalThis.fetch = (async (r: Request) => (passed.push(r.url), new Response("pages", { status: 200 }))) as typeof fetch;
  try {
    const n = await req("https://bondxtech.com/admincontrolx/y?z=1");
    assert.equal(await n.text(), "pages");
    assert.equal(n.headers.get("x-robots-tag"), null);
    assert.deepEqual(passed, ["https://bondxtech.com/admincontrolx/y?z=1"]);
  } finally {
    globalThis.fetch = real;
  }
});

test("console: never on a clinic subdomain or another host; the apex serves nothing else", async () => {
  for (const u of ["https://elmagd.bondxtech.com/admincontrol/", "https://elmagd.bondxtech.com/admincontrol",
    "https://static.bondxtech.com/admincontrol/", "https://www.bondxtech.com/admincontrol/", "https://admincontrol.bondxtech.com/",
    "https://elmagd--code.bondxtech.com/admincontrol/", "https://bondxtech.com.evil.io/admincontrol/", "https://evilbondxtech.com/admincontrol/"]) {
    reads.length = 0;
    const r = await req(u);
    assert.notEqual(r.status, 200, u);
    assert.notEqual(r.headers.get("x-robots-tag"), "noindex, nofollow", u);
    assert.ok(!reads.some((k) => k.startsWith("platform/admincontrol/")), u);
    assert.ok(!(await r.text()).includes("console"), u);
  }
  for (const p of ["/", "/index.html", "/platform/admincontrol/index.html", "/_lib/x.webp"]) {
    assert.equal((await req("https://bondxtech.com" + p)).status, 404, p);
  }
  assert.ok(RESERVED.has("admincontrol"));
  assert.equal(siteLabel("admincontrol.bondxtech.com", "bondxtech.com"), null);
});

test("console helpers: paths, CSP and hashes match the build tool", async () => {
  assert.deepEqual(consoleFile(ADMIN_CONSOLE), { redirect: "/admincontrol/" });
  assert.deepEqual(consoleFile("/admincontrol/"), { file: "index.html", type: "text/html; charset=utf-8" });
  assert.equal(consoleFile("/admincontrolx"), null);
  assert.equal(consoleFile("/admincontrol/../x.js"), null);
  assert.match(consoleCsp("https://evil.example"), /connect-src 'none'/);
  assert.deepEqual(await inlineScriptHashes(`<script>${INLINE}</script><script src="a.js"></script><script>é</script>`), [sha(INLINE), sha("é")]);
  // The pinned supabase-js is the one tool/build_admin_site.py checks and hashes (SRI).
  const tool = readFileSync(new URL("../../tool/build_admin_site.py", import.meta.url), "utf8");
  assert.ok(tool.includes(`SUPABASE_JS = '${CONSOLE_SUPABASE_JS}'`));
});
