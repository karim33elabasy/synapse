// Edge bundle delivery (build_schema.mjs; sites-ai/load.ts and platform-admin/load.ts over _shared/edge_asset.ts): the
// functions deploy only small ASCII files; each bundle is a content-hashed platform file checked by SHA-256 before use.
// Live check of the published copies: SITE_AI_LIVE=1 deno test --no-check -A test/edge_bundle.test.ts
import nodeAssert from "node:assert/strict";
const assert = (v: unknown, msg?: string) => nodeAssert.ok(v, msg);
const assertEquals = (a: unknown, b: unknown) => nodeAssert.deepStrictEqual(a, b);
async function assertRejects<E extends Error>(f: () => Promise<unknown>, cls: new (...a: never[]) => E): Promise<E> {
  try {
    await f();
  } catch (e) {
    nodeAssert.ok(e instanceof cls, String(e));
    return e as E;
  }
  throw new Error("did not reject");
}
import { SITE_AI_BYTES, SITE_AI_SHA256, SITE_AI_URL } from "../../supabase/functions/sites-ai/site_ai.js";
import { DesignDataUnavailable, evaluate, loadSiteAi, SITE_AI_EXPORTS } from "../../supabase/functions/sites-ai/load.ts";
import { SITE_SCHEMA_BYTES, SITE_SCHEMA_SHA256, SITE_SCHEMA_URL } from "../../supabase/functions/platform-admin/site_schema.js";
import { EdgeAssetUnavailable, loadSiteSchema, SITE_SCHEMA_EXPORTS } from "../../supabase/functions/platform-admin/load.ts";

const fnDir = new URL("../../supabase/functions/sites-ai/", import.meta.url);
const name = SITE_AI_URL.split("/").pop()!;
const local = new URL(`../edge/${name}`, import.meta.url);
const schemaName = SITE_SCHEMA_URL.split("/").pop()!;
const schemaLocal = new URL(`../edge/${schemaName}`, import.meta.url);
const adminDir = new URL("../../supabase/functions/platform-admin/", import.meta.url);
const hex = (b: ArrayBuffer | Uint8Array) => [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, "0")).join("");
const serve = (body: Uint8Array | string, status = 200) => (() => Promise.resolve(new Response(body, { status }))) as typeof fetch;

Deno.test("edge bundle: the hash constant matches the data file, the URL names it", async () => {
  const bytes = await Deno.readFile(local);
  assertEquals(bytes.length, SITE_AI_BYTES);
  assertEquals(hex(await crypto.subtle.digest("SHA-256", bytes)), SITE_AI_SHA256);
  assertEquals(name, `site_ai.${SITE_AI_SHA256.slice(0, 16)}.js`);
  assert(/^https:\/\/static\.bondxtech\.com\/_edge\/site_ai\.[0-9a-f]{16}\.js$/.test(SITE_AI_URL));
  // Only the current bundles are kept next to it (one per function).
  const others = [...Deno.readDirSync(new URL("../edge/", import.meta.url))].map((e) => e.name).filter((n) => n !== name && n !== schemaName);
  assertEquals(others, []);
});

Deno.test("edge bundle: every file deployed with sites-ai is pure ASCII and small", () => {
  const files = [...Deno.readDirSync(fnDir)].map((e) => e.name).sort();
  assertEquals(files, ["index.ts", "load.ts", "site_ai.js"]);
  let total = 0;
  for (const f of files) {
    const b = Deno.readFileSync(new URL(f, fnDir));
    total += b.length;
    assert(b.every((x) => x < 0x80), `${f} is not ASCII`);
  }
  assert(Deno.readFileSync(new URL("site_ai.js", fnDir)).length < 1024);
  assert(total < 40_000, `deployed files are ${total} bytes`);
});

Deno.test("edge bundle: the loader accepts the exact bytes and returns the AI check", async () => {
  const bytes = await Deno.readFile(local);
  const { mod, via } = await loadSiteAi({ fetch: serve(bytes) });
  assertEquals(via, "function");
  for (const k of SITE_AI_EXPORTS) assert(mod[k] !== undefined, k);
  const ok = mod.validateSite({ subdomain: "check", default_lang: "ar", extra_langs: ["en"] }, [
    { slug: "", kind: "home", title: {}, draft: { schema: 2, sections: [] } },
  ]);
  assertEquals(typeof ok.ok, "boolean");
  assert(Object.keys(mod.AI_EXAMPLES).includes("atelier:home"));
  assert(mod.aiSystemV2("draft_page").length > 100);
});

Deno.test("edge bundle: other bytes, other sizes, errors and timeouts are refused (no fallback)", async () => {
  const bytes = await Deno.readFile(local);
  const flipped = bytes.slice();
  flipped[1000] ^= 1;
  let calls = 0;
  const counting = (() => (calls++, Promise.resolve(new Response(flipped)))) as typeof fetch;
  const e1 = await assertRejects(() => loadSiteAi({ fetch: counting }), DesignDataUnavailable);
  assertEquals(e1.reason, "hash_mismatch");
  assertEquals(calls, 2); // one retry
  assertEquals((await assertRejects(() => loadSiteAi({ fetch: serve(bytes.slice(1)) }), DesignDataUnavailable)).reason, "size_mismatch");
  assertEquals((await assertRejects(() => loadSiteAi({ fetch: serve("nope", 404) }), DesignDataUnavailable)).reason, "http_404");
  const down = (() => Promise.reject(new TypeError("down"))) as typeof fetch;
  assertEquals((await assertRejects(() => loadSiteAi({ fetch: down }), DesignDataUnavailable)).reason, "network");
  const slow = ((_u: string, init?: RequestInit) =>
    new Promise((_r, rej) => init?.signal?.addEventListener("abort", () => rej(new DOMException("t", "AbortError"))))) as typeof fetch;
  assertEquals((await assertRejects(() => loadSiteAi({ fetch: slow, timeoutMs: 20 }), DesignDataUnavailable)).reason, "timeout");
  // A text with the right hash but without the expected exports is refused too.
  const other = new TextEncoder().encode("var __siteAi = { validateSite: 1 };");
  const sha = hex(await crypto.subtle.digest("SHA-256", other));
  assertEquals((await assertRejects(() => loadSiteAi({ fetch: serve(other), sha256: sha, bytes: other.length }), DesignDataUnavailable)).reason, "bad_exports");
  assertEquals((await assertRejects(() => evaluate("throw 1"), DesignDataUnavailable)).reason, "bundle_error");
});

Deno.test("edge schema: the hash constant matches the data file, the URL names it", async () => {
  const bytes = await Deno.readFile(schemaLocal);
  assertEquals(bytes.length, SITE_SCHEMA_BYTES);
  assertEquals(hex(await crypto.subtle.digest("SHA-256", bytes)), SITE_SCHEMA_SHA256);
  assertEquals(schemaName, `site_schema.${SITE_SCHEMA_SHA256.slice(0, 16)}.js`);
  assert(/^https:\/\/static\.bondxtech\.com\/_edge\/site_schema\.[0-9a-f]{16}\.js$/.test(SITE_SCHEMA_URL));
});

Deno.test("edge schema: platform-admin deploys only small ASCII files (no inline bundle)", () => {
  const files = [...Deno.readDirSync(adminDir)].map((e) => e.name).filter((f) => !f.endsWith("_test.ts")).sort();
  assertEquals(files, ["ai_control.ts", "index.ts", "load.ts", "site_schema.js"]);
  let total = 0;
  for (const f of files) {
    const b = Deno.readFileSync(new URL(f, adminDir));
    total += b.length;
    if (f !== "index.ts") assert(b.every((x) => x < 0x80), `${f} is not ASCII`); // index.ts has Arabic words; sent byte-exact
  }
  assert(Deno.readFileSync(new URL("site_schema.js", adminDir)).length < 1024);
  assert(total < 100_000, `deployed files are ${total} bytes`);
  assert(Deno.readFileSync(new URL("../_shared/edge_asset.ts", adminDir)).every((x) => x < 0x80));
});

Deno.test("edge schema: the loader accepts the exact bytes and the schema validates", async () => {
  const bytes = await Deno.readFile(schemaLocal);
  const { mod, via } = await loadSiteSchema({ fetch: serve(bytes) });
  assertEquals(via, "function");
  for (const k of SITE_SCHEMA_EXPORTS) assert(mod[k] !== undefined, k);
  const ok = mod.validateSite({ subdomain: "template-check", default_lang: "ar", extra_langs: ["en"] }, [
    { slug: "", kind: "home", title: {}, draft: { schema: 2, sections: [] } },
  ], mod.DEFAULT_LANGUAGES, { customCode: false });
  assertEquals(typeof ok.ok, "boolean");
  assertEquals(typeof mod.errorDetail, "function");
});

Deno.test("edge schema: other bytes, other sizes, errors and timeouts are refused (no fallback)", async () => {
  const bytes = await Deno.readFile(schemaLocal);
  const flipped = bytes.slice();
  flipped[1000] ^= 1;
  assertEquals((await assertRejects(() => loadSiteSchema({ fetch: serve(flipped) }), EdgeAssetUnavailable)).reason, "hash_mismatch");
  assertEquals((await assertRejects(() => loadSiteSchema({ fetch: serve(bytes.slice(1)) }), EdgeAssetUnavailable)).reason, "size_mismatch");
  assertEquals((await assertRejects(() => loadSiteSchema({ fetch: serve("nope", 404) }), EdgeAssetUnavailable)).reason, "http_404");
  const down = (() => Promise.reject(new TypeError("down"))) as typeof fetch;
  assertEquals((await assertRejects(() => loadSiteSchema({ fetch: down }), EdgeAssetUnavailable)).reason, "network");
  const slow = ((_u: string, init?: RequestInit) =>
    new Promise((_r, rej) => init?.signal?.addEventListener("abort", () => rej(new DOMException("t", "AbortError"))))) as typeof fetch;
  assertEquals((await assertRejects(() => loadSiteSchema({ fetch: slow, timeoutMs: 20 }), EdgeAssetUnavailable)).reason, "timeout");
  // The sites-ai bundle (right shape for its own loader) is not the schema: wrong hash for this URL.
  const ai = await Deno.readFile(local);
  assertEquals((await assertRejects(() => loadSiteSchema({ fetch: serve(ai) }), EdgeAssetUnavailable)).reason, "size_mismatch");
});

Deno.test({
  name: "edge bundle: the published copy (live) has the right hash and loads",
  ignore: Deno.env.get("SITE_AI_LIVE") !== "1",
  async fn() {
    const { mod, via } = await loadSiteAi();
    assertEquals(via, "function");
    assertEquals(typeof mod.cleanAiPageV2, "function");
    const { mod: sch } = await loadSiteSchema();
    assertEquals(typeof sch.validateSite, "function");
  },
});
