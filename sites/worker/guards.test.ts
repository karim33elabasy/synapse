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

test("booking: honeypot and too fast are silent, ids and key checked, unknown keys dropped", async () => {
  const { checkBook, slotsQuery, crossSite } = await import("./guards.ts");
  const ok = {
    page: "", name: "Ali", phone: "+201001234567", consent: "consent.v1", idem: "k".repeat(20),
    doctor_id: "71dc6826-f45f-5e7f-944e-efcc59f231d8", day: "2026-12-05", time: "10:30",
    website: "", elapsed_ms: 5000, turnstile: "t".repeat(20),
  };
  const send = checkBook(JSON.stringify({ ...ok, org_id: "x" }), 3);
  assert.equal(send.kind, "send");
  if (send.kind === "send") assert.ok(!("org_id" in send.payload) && send.payload.page === "");
  assert.equal(checkBook(JSON.stringify({ ...ok, website: "x" }), 3).kind, "silent");
  assert.equal(checkBook(JSON.stringify({ ...ok, elapsed_ms: 10 }), 3).kind, "silent");
  assert.equal(checkBook(JSON.stringify({ ...ok, turnstile: "" }), 3).kind, "refuse");
  assert.equal(checkBook(JSON.stringify({ ...ok, idem: "short" }), 3).kind, "refuse");
  assert.equal(checkBook(JSON.stringify({ ...ok, doctor_id: "1 or 1=1" }), 3).kind, "refuse");
  assert.equal(checkBook(JSON.stringify({ ...ok, time: "10:31" }), 3).kind, "refuse");
  const dec1 = Date.parse("2026-12-01T10:00:00Z");
  assert.deepEqual(slotsQuery(new URLSearchParams("doctor=71DC6826-F45F-5E7F-944E-EFCC59F231D8&from=2026-12-01"), dec1),
    { doctor_id: "71dc6826-f45f-5e7f-944e-efcc59f231d8", from: "2026-12-01" });
  // T070: dates far in the past or the future are refused (they would only multiply cache keys into SQL calls).
  assert.equal(slotsQuery(new URLSearchParams("doctor=71dc6826-f45f-5e7f-944e-efcc59f231d8&from=2020-01-01"), dec1), null);
  assert.equal(slotsQuery(new URLSearchParams("doctor=71dc6826-f45f-5e7f-944e-efcc59f231d8&to=2027-12-01"), dec1), null);
  assert.ok(slotsQuery(new URLSearchParams("doctor=71dc6826-f45f-5e7f-944e-efcc59f231d8&to=2027-03-01"), dec1));
  assert.equal(slotsQuery(new URLSearchParams("doctor=x")), null);
  assert.equal(slotsQuery(new URLSearchParams("doctor=71dc6826-f45f-5e7f-944e-efcc59f231d8&from=tomorrow")), null);
  assert.ok(crossSite("cross-site") && !crossSite("same-origin") && !crossSite(null));
});

test("T070: the editor link's page slug is a plain slug only", async () => {
  const { EDITOR_PAGE } = await import("./guards.ts");
  for (const ok of ["privacy", "offer-2", "a"]) assert.ok(EDITOR_PAGE.test(ok), ok);
  for (const bad of ["", "../x", "a/b", "A", "x?y", "//evil.example", "%2e%2e", "a".repeat(41)]) assert.ok(!EDITOR_PAGE.test(bad), bad);
});

test("T070 F2: the view cap closes on the pointer flag or on this isolate's own count", async () => {
  const { viewCapOver } = await import("./guards.ts");
  assert.equal(viewCapOver(undefined, null, 10_000), false); // no cap
  assert.equal(viewCapOver(true, 500, 0), true); // SQL says over
  assert.equal(viewCapOver(false, 10, 9), false);
  assert.equal(viewCapOver(false, 10, 10), true); // the local count used the views left
  assert.equal(viewCapOver(false, 0, 0), true);
});
