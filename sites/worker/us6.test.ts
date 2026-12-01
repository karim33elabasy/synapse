// US6 (spec 024) Worker helpers: `/q/<code>` routes and targets, the sticky 50/50 A / B split, the form's event id.
// Run: `node --test sites/worker/us6.test.ts` (Node 22, type stripping).
import { test } from "node:test";
import assert from "node:assert/strict";
import { checkForm, cookieValue, qrRoute, qrTarget, splitPage } from "./guards.ts";

test("/q routes: a six-character code or its .svg; anything else is not a QR route", () => {
  assert.deepEqual(qrRoute("/q/k3m9xq"), { code: "k3m9xq", svg: false });
  assert.deepEqual(qrRoute("/q/k3m9xq.svg"), { code: "k3m9xq", svg: true });
  for (const p of ["/q/xxxx", "/q/K3M9XQ", "/q/k3m9xq/", "/q/k3m9xq.png", "/q/../x", "/q/", "/q/k3m9xq1"]) {
    assert.equal(qrRoute(p), null, p);
  }
});

test("/q targets: the page with a neutral campaign; odd paths fall back to the home page", () => {
  assert.equal(qrTarget("/", "k3m9xq"), "/?utm_source=qr&utm_medium=print&utm_campaign=k3m9xq");
  assert.equal(qrTarget("/offer-dec/", "k3m9xq"), "/offer-dec/?utm_source=qr&utm_medium=print&utm_campaign=k3m9xq");
  assert.equal(qrTarget("//evil.com/", "k3m9xq"), "/?utm_source=qr&utm_medium=print&utm_campaign=k3m9xq");
  assert.equal(qrTarget("https://evil.com", null), "/");
  assert.equal(qrTarget("/", "<x>"), "/", "a retired code (no campaign) or a bad one adds nothing");
});

test("A / B: a new visitor gets a variant and a cookie, 50/50; a returning one keeps theirs", () => {
  const ab = { "offer-dec": "offer-dec-b", "": "v-b" };
  const langs = ["ar", "en"];
  const a = splitPage("/offer-dec/", langs, ab, null, 0.1)!;
  assert.deepEqual([a.path, a.variant], ["/offer-dec/", "a"]);
  assert.match(a.setCookie!, /^sv_offer-dec=a; Path=\/; Max-Age=2592000; Secure; HttpOnly; SameSite=Lax$/);
  const b = splitPage("/en/offer-dec/", langs, ab, null, 0.9)!;
  assert.deepEqual([b.path, b.variant], ["/en/offer-dec-b/", "b"]);
  const kept = splitPage("/offer-dec/", langs, ab, "x=1; sv_offer-dec=b", 0.1)!;
  assert.deepEqual([kept.path, kept.variant, kept.setCookie], ["/offer-dec-b/", "b", null]);
  const root = splitPage("/", langs, ab, null, 0.7)!;
  assert.equal(root.path, "/v-b/");
  assert.match(root.setCookie!, /^sv_home=b;/);
  // About half of many new visitors see B.
  let nb = 0;
  for (let i = 0; i < 1000; i++) if (splitPage("/offer-dec/", langs, ab, null, Math.random())!.variant === "b") nb++;
  assert.ok(nb > 400 && nb < 600, String(nb));
});

test("A / B: pages not under test, assets, a forged cookie and a bad map change nothing", () => {
  const ab = { "offer-dec": "offer-dec-b" };
  assert.equal(splitPage("/privacy/", ["ar"], ab, null, 0.9), null);
  assert.equal(splitPage("/assets/site.css", ["ar"], ab, null, 0.9), null);
  assert.equal(splitPage("/offer-dec/", ["ar"], undefined, null, 0.9), null);
  assert.equal(splitPage("/offer-dec/", ["ar"], { "offer-dec": "../x" }, null, 0.9), null);
  const forged = splitPage("/offer-dec/", ["ar"], ab, "sv_offer-dec=<script>", 0.1)!;
  assert.equal(forged.variant, "a");
  assert.match(forged.setCookie!, /=a;/);
  assert.equal(cookieValue("a=1; sv_x=b", "sv_x"), "b");
});

test("form: the event id goes on to SQL with the other kept keys", () => {
  const ok = { page: "", name: "Visitor", phone: "01012345678", consent: "v1", elapsed_ms: 5000, turnstile: "x".repeat(20),
    event_id: "0b6f3c1e-1111-4a1a-8a1a-111111111111" };
  const c = checkForm(JSON.stringify(ok), 3);
  assert.equal(c.kind, "send");
  assert.equal(c.kind === "send" && c.payload.event_id, ok.event_id);
  assert.equal(checkForm(JSON.stringify({ ...ok, event_id: "x".repeat(37) }), 3).kind, "refuse");
});
