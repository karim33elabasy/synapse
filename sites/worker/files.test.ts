// Clinic files on R2 (files.ts): no token, another clinic, a missing permission, the quota, type sniffing, origins,
// signed links, odd keys, and that only the app host serves the routes. PostgREST is faked: it answers the way the
// SQL functions of migration 20270570010000 do for each made-up person.
import { test } from "node:test";
import assert from "node:assert/strict";
import { FILE_KEY, sniffFile } from "./files.ts";
import worker from "./index.ts";

const ORG = "11111111-1111-4111-8111-111111111111";
const OTHER = "22222222-2222-4222-8222-222222222222";
const ID = "33333333-3333-4333-8333-333333333333";
const C = "44444444-4444-4444-8444-444444444444";
const tok = (who: string) => `Bearer ${Buffer.from('{"alg":"HS256"}').toString("base64url")}.${Buffer.from(`{"sub":"${who}"}`).toString("base64url")}.signaturesignature`;
const OWNER = tok("owner");
const ACCOUNTANT = tok("accountant");
const FULL = tok("full"); // a clinic whose storage is full
const BAD = tok("expired");

const store = new Map<string, { b: Uint8Array; type: string }>();
const calls: string[] = [];
(globalThis as unknown as { caches: unknown }).caches = { default: { match: async () => undefined, put: async () => undefined } };
const env = {
  ROOT_DOMAIN: "bondxtech.com", SUPABASE_URL: "https://x.supabase.co", SUPABASE_ANON_KEY: "anon", TURNSTILE_SITE_KEY: "x",
  SITES_SECRET: "s".repeat(64), TURNSTILE_SECRET: "x", IP_SALT: "x",
  SITES: {
    get: async (k: string) => {
      const o = store.get(k);
      return o ? { body: new Response(o.b).body, uploaded: new Date(), httpMetadata: { contentType: o.type } } : null;
    },
    head: async () => null,
    put: async (k: string, v: Uint8Array, o: { httpMetadata: { contentType: string } }) => void store.set(k, { b: v, type: o.httpMetadata.contentType }),
    delete: async (k: string) => void store.delete(k),
  },
  SITES_KV: { get: async () => null, put: async () => undefined, delete: async () => undefined },
};
const ctx = { waitUntil: () => undefined, passThroughOnException: () => undefined };

const refuse = (message: string, status = 400) => new Response(JSON.stringify({ code: "P0001", message }), { status });
globalThis.fetch = (async (input: string | URL | Request, init?: RequestInit) => {
  const u = String(input instanceof Request ? input.url : input);
  const fn = u.split("/rpc/")[1];
  const auth = new Headers(init?.headers).get("authorization") ?? "";
  const args = JSON.parse(String(init?.body ?? "{}")) as { p_key: string; p_bytes?: number };
  calls.push(fn);
  if (auth === BAD) return new Response(JSON.stringify({ message: "JWT expired" }), { status: 401 });
  if (!args.p_key.startsWith(ORG + "/")) return refuse("not_allowed");
  const patient = args.p_key.includes("/patients/");
  if (auth === ACCOUNTANT && patient) return refuse("not_allowed");
  if (fn === "clinic_file_begin") {
    if (auth === FULL) return refuse("quota");
    return Response.json({ exists: false, area: patient ? "patients" : "expenses", org: ORG });
  }
  if (fn === "clinic_file_open") return Response.json({ mime: args.p_key.endsWith(".pdf") ? "application/pdf" : "image/png" });
  if (fn === "clinic_file_remove") return Response.json({ removed: true });
  return new Response("{}", { status: 404 });
}) as typeof fetch;

const PNG = new Uint8Array([
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a,
  0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52, 0, 0, 0, 1, 0, 0, 0, 1, 8, 2, 0, 0, 0, 1, 2, 3, 4,
  0, 0, 0, 4, 0x74, 0x45, 0x58, 0x74, 0x47, 0x50, 0x53, 0x21, 1, 2, 3, 4, // tEXt "GPS!": dropped
  0, 0, 0, 1, 0x49, 0x44, 0x41, 0x54, 0, 1, 2, 3, 4,
  0, 0, 0, 0, 0x49, 0x45, 0x4e, 0x44, 1, 2, 3, 4,
]);
const PDF = new TextEncoder().encode("%PDF-1.4\n%%EOF\n");
const HTML = new TextEncoder().encode("<html><script>alert(1)</script></html>");

const call = (method: string, path: string, o: { auth?: string; body?: Uint8Array; origin?: string; host?: string } = {}) => {
  const h = new Headers();
  if (o.auth) h.set("authorization", o.auth);
  if (o.origin) h.set("origin", o.origin);
  return worker.fetch(new Request(`https://${o.host ?? "app.bondxtech.com"}${path}`, { method, headers: h, body: o.body }), env as never, ctx as never);
};
const exp = `${ORG}/expenses/${ID}.png`;
const pat = `${ORG}/patients/${C}/${ID}.pdf`;

test("keys: only the known shapes", () => {
  assert.ok(FILE_KEY.test(exp));
  assert.ok(FILE_KEY.test(pat));
  assert.ok(FILE_KEY.test(`${ORG}/expenses/vb-${ID}.jpg`));
  assert.ok(FILE_KEY.test(`${ORG}/logo.png`));
  for (const k of [`${ORG}/../x.png`, `${ORG}/expenses/${ID}.html`, `${ORG}/logo.pdf`, `${ORG}/expenses/${ID}.png/x`, `x/expenses/${ID}.png`]) {
    assert.ok(!FILE_KEY.test(k), k);
  }
});

test("type comes from the bytes", () => {
  assert.equal(sniffFile(PNG), "image/png");
  assert.equal(sniffFile(PDF), "application/pdf");
  assert.equal(sniffFile(HTML), null);
  assert.equal(sniffFile(new Uint8Array([0xff, 0xd8, 0xff, 0xe0])), "image/jpeg");
});

test("no token, a bad token: 401, nothing stored", async () => {
  assert.equal((await call("PUT", `/_files/o/${exp}`, { body: PNG })).status, 401);
  assert.equal((await call("GET", `/_files/o/${exp}`)).status, 401);
  assert.equal((await call("PUT", `/_files/o/${exp}`, { auth: "Bearer nope", body: PNG })).status, 401);
  assert.equal((await call("PUT", `/_files/o/${exp}`, { auth: BAD, body: PNG })).status, 401);
  assert.equal(store.size, 0);
});

test("upload: stored under clinic/, metadata dropped; read back with the token", async () => {
  const r = await call("PUT", `/_files/o/${exp}`, { auth: OWNER, body: PNG });
  assert.equal(r.status, 201);
  const kept = store.get(`clinic/${exp}`);
  assert.ok(kept);
  assert.equal(kept.type, "image/png");
  assert.ok(kept.b.length < PNG.length, "the tEXt chunk is gone");
  const g = await call("GET", `/_files/o/${exp}`, { auth: OWNER });
  assert.equal(g.status, 200);
  assert.equal(g.headers.get("content-type"), "image/png");
  assert.match(g.headers.get("content-security-policy") ?? "", /sandbox/);
  assert.equal(g.headers.get("x-content-type-options"), "nosniff");
});

test("another clinic and a missing permission are refused", async () => {
  assert.equal((await call("PUT", `/_files/o/${OTHER}/expenses/${ID}.png`, { auth: OWNER, body: PNG })).status, 403);
  assert.equal(store.has(`clinic/${OTHER}/expenses/${ID}.png`), false);
  assert.equal((await call("PUT", `/_files/o/${pat}`, { auth: OWNER, body: PDF })).status, 201);
  assert.equal((await call("GET", `/_files/o/${pat}`, { auth: ACCOUNTANT })).status, 403);
  assert.equal((await call("POST", `/_files/link/${pat}`, { auth: ACCOUNTANT })).status, 403);
  assert.equal((await call("DELETE", `/_files/o/${pat}`, { auth: ACCOUNTANT })).status, 403);
  assert.ok(store.has(`clinic/${pat}`));
});

test("a full clinic is refused with 507 quota and nothing is stored", async () => {
  const k = `${ORG}/expenses/vb-${ID}.pdf`;
  const r = await call("PUT", `/_files/o/${k}`, { auth: FULL, body: PDF });
  assert.equal(r.status, 507);
  assert.deepEqual(await r.json(), { code: "quota" });
  assert.equal(store.has(`clinic/${k}`), false);
});

test("wrong or disguised types are refused before the database is asked", async () => {
  const before = calls.length;
  assert.equal((await call("PUT", `/_files/o/${ORG}/expenses/${ID}.jpg`, { auth: OWNER, body: HTML })).status, 415);
  assert.equal((await call("PUT", `/_files/o/${ORG}/expenses/${ID}.jpg`, { auth: OWNER, body: PDF })).status, 415);
  assert.equal((await call("PUT", `/_files/o/${ORG}/expenses/${ID}.jpg`, { auth: OWNER, body: new Uint8Array(6 * 1024 * 1024) })).status, 413);
  assert.equal(calls.length, before);
});

test("signed link opens for a while; a changed one does not", async () => {
  const r = await call("POST", `/_files/link/${pat}`, { auth: OWNER });
  assert.equal(r.status, 200);
  const { url } = (await r.json()) as { url: string };
  assert.ok(url.startsWith("https://app.bondxtech.com/_files/s/"));
  const p = new URL(url);
  assert.equal((await call("GET", p.pathname + p.search)).status, 200);
  assert.equal((await call("GET", p.pathname + p.search.replace(/s=./, "s=A"))).status, 403);
  assert.equal((await call("GET", `/_files/s/${exp}` + p.search)).status, 403, "a signature is bound to its key");
});

test("delete frees the file", async () => {
  assert.equal((await call("DELETE", `/_files/o/${exp}`, { auth: OWNER })).status, 200);
  assert.equal(store.has(`clinic/${exp}`), false);
});

test("origins: the app and no origin (desktop) only; preflight answers the app", async () => {
  assert.equal((await call("GET", `/_files/o/${pat}`, { auth: OWNER, origin: "https://evil.example" })).status, 403);
  const p = await call("OPTIONS", `/_files/o/${pat}`, { origin: "https://app.bondxtech.com" });
  assert.equal(p.status, 204);
  assert.equal(p.headers.get("access-control-allow-origin"), "https://app.bondxtech.com");
  assert.match(p.headers.get("access-control-allow-headers") ?? "", /authorization/);
  const g = await call("GET", `/_files/o/${pat}`, { auth: OWNER, origin: "https://app.bondxtech.com" });
  assert.equal(g.status, 200);
  assert.equal(g.headers.get("access-control-allow-origin"), "https://app.bondxtech.com");
});

test("odd paths are 404 and a clinic site host never serves clinic files", async () => {
  assert.equal((await call("GET", `/_files/o/${ORG}/expenses/../../x.png`, { auth: OWNER })).status, 404);
  assert.equal((await call("GET", `/_files/zz/${pat}`, { auth: OWNER })).status, 404);
  const site = await call("GET", `/_files/o/${pat}`, { auth: OWNER, host: "clinic.bondxtech.com" });
  assert.notEqual(site.status, 200);
});
