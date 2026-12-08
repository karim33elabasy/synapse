// The quick web build on app.<root>: files from R2 platform/webapp/, SPA fallback, wasm type, never on other hosts.
import { test } from "node:test";
import assert from "node:assert/strict";
import { webappFile } from "./guards.ts";
import worker from "./index.ts";

const files = new Map<string, string>([
  ["platform/webapp/index.html", "<!doctype html><title>app</title>"],
  ["platform/webapp/sqlite3.wasm", "wasm"],
  ["platform/webapp/main.dart.js", "js"],
]);
(globalThis as unknown as { caches: unknown }).caches = { default: { match: async () => undefined, put: async () => undefined } };
const env = {
  ROOT_DOMAIN: "bondxtech.com", SUPABASE_URL: "https://x.supabase.co", SUPABASE_ANON_KEY: "x", TURNSTILE_SITE_KEY: "x",
  SITES_SECRET: "s".repeat(64), TURNSTILE_SECRET: "x", IP_SALT: "x",
  SITES: {
    get: async (k: string) => (files.has(k) ? { body: new Response(files.get(k)).body, uploaded: new Date(), httpMetadata: {} } : null),
    head: async () => null, put: async () => undefined,
  },
  SITES_KV: { get: async () => null, put: async () => undefined, delete: async () => undefined },
};
const ctx = { waitUntil: () => undefined, passThroughOnException: () => undefined };
const get = (u: string, method = "GET") => worker.fetch(new Request(u, { method }), env as never, ctx as never);

test("app host serves the index, files with their types, and falls back to index.html for routes", async () => {
  let r = await get("https://app.bondxtech.com/");
  assert.equal(r.status, 200);
  assert.match(r.headers.get("content-type") ?? "", /text\/html/);
  assert.equal(r.headers.get("x-robots-tag"), "noindex, nofollow");
  assert.match(r.headers.get("cache-control") ?? "", /no-store/);
  r = await get("https://app.bondxtech.com/sqlite3.wasm");
  assert.equal(r.status, 200);
  assert.equal(r.headers.get("content-type"), "application/wasm");
  r = await get("https://app.bondxtech.com/patients/42");
  assert.equal(r.status, 200);
  assert.equal(await r.text(), "<!doctype html><title>app</title>");
});

test("a missing asset is 404, odd names are refused, other hosts never serve the build", async () => {
  assert.equal((await get("https://app.bondxtech.com/nope.js")).status, 404);
  assert.equal(webappFile("/../secret"), null);
  assert.equal(webappFile("/.env"), null);
  assert.equal((await get("https://app.bondxtech.com/", "POST")).status, 405);
  const other = await get("https://elmagd.bondxtech.com/sqlite3.wasm");
  assert.notEqual(other.headers.get("content-type"), "application/wasm");
});
