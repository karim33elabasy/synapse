// Worker guards (T026). Run: `node --test sites/worker/guards.test.ts` (Node 22, type stripping).
import { test } from "node:test";
import assert from "node:assert/strict";
import { checkForm, fileFor, pageSlug, readLimited, sameOrigin, siteLabel } from "./guards.ts";

test("host names: apex, www, reserved, deep and malformed names serve nothing", () => {
  const root = "bondxtech.com";
  assert.equal(siteLabel("elmagd.bondxtech.com", root), "elmagd");
  for (const h of ["bondxtech.com", "www.bondxtech.com", "admin.bondxtech.com", "a.b.bondxtech.com", "x.bondxtech.com",
    "a--b.bondxtech.com", "elmagd.bondxtech.com.evil.io", "elmagdbondxtech.com"]) {
    assert.equal(siteLabel(h, root), null, h);
  }
});

test("paths: no traversal, internal paths cannot reach other keys", () => {
  assert.deepEqual(fileFor("/"), { file: "index.html" });
  assert.deepEqual(fileFor("/en/"), { file: "en/index.html" });
  assert.deepEqual(fileFor("/privacy"), { file: "privacy/index.html", redirect: "/privacy/" });
  for (const p of ["/../x", "/a/../b", "/.env", "//x", "/a%2f..", "/A/"]) assert.equal(fileFor(p), null, p);
  assert.equal(pageSlug("/en/privacy/", ["ar", "en"]), "privacy");
  assert.equal(pageSlug("/", ["ar", "en"]), "");
});

test("form: honeypot and too fast are silent, missing token refused, unknown keys dropped", () => {
  const ok = { page: "", name: "Ali", phone: "01001234567", website: "", elapsed_ms: 5000, turnstile: "t".repeat(20) };
  const send = checkForm(JSON.stringify({ ...ok, org_id: "x", site_id: "y" }), 3);
  assert.equal(send.kind, "send");
  if (send.kind === "send") assert.deepEqual(Object.keys(send.payload).sort(), ["name", "page", "phone"]);
  assert.equal(checkForm(JSON.stringify({ ...ok, website: "http://spam" }), 3).kind, "silent");
  assert.equal(checkForm(JSON.stringify({ ...ok, elapsed_ms: 500 }), 3).kind, "silent");
  assert.equal(checkForm(JSON.stringify({ ...ok, turnstile: "" }), 3).kind, "refuse");
  assert.equal(checkForm(JSON.stringify({ ...ok, name: { $ne: 1 } }), 3).kind, "refuse");
  assert.equal(checkForm("[1]", 3).kind, "refuse");
  assert.ok(sameOrigin("https://elmagd.bondxtech.com", "elmagd.bondxtech.com"));
  assert.ok(!sameOrigin("https://evil.io", "elmagd.bondxtech.com"));
  assert.ok(!sameOrigin(null, "elmagd.bondxtech.com"));
});

test("body over the limit is refused before parsing, even without content-length", async () => {
  const big = new ReadableStream({
    start(c) {
      c.enqueue(new TextEncoder().encode("x".repeat(5000)));
      c.close();
    },
  });
  const req = new Request("https://e.bondxtech.com/_api/form", { method: "POST", body: big, duplex: "half" } as RequestInit);
  assert.equal(await readLimited(req, 4096), null);
  assert.equal(await readLimited(new Request("https://e/", { method: "POST", body: "{}" }), 4096), "{}");
});
