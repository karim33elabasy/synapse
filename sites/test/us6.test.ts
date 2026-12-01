// US6 (spec 024): QR images, the pixel allow-list and the A / B variant pages in the renderer.
// Run: `deno test --allow-read sites/test` (the QR reference is read from fixtures).

import assert from "node:assert/strict";
import { CSP, qrMatrix, qrSvg, render } from "../src/index.ts";
import type { OutputFile, Page } from "../src/index.ts";
import { DATA, PAGE_CODES, siteFor } from "./fixtures/elmagd.ts";

const file = (files: OutputFile[], path: string) => files.find((x) => x.path === path)?.body ?? null;

Deno.test("QR: the same modules as an independent encoder (python qrcode), versions 3 and 7, level M", async () => {
  const ref = JSON.parse(await Deno.readTextFile(new URL("./fixtures/qr_reference.json", import.meta.url)));
  for (const c of ref.cases) {
    const m = qrMatrix(c.text, c.mask);
    assert.equal(m.version, c.version);
    assert.deepEqual(m.modules.map((r) => r.map((b) => (b ? "1" : "0")).join("")), c.rows);
  }
});

Deno.test("QR: an SVG with a quiet zone, the smallest version and a chosen mask", () => {
  const m = qrMatrix("https://elmagd.bondxtech.com/q/k3m9xq");
  assert.equal(m.version, 3);
  assert.ok(m.mask >= 0 && m.mask < 8);
  const svg = qrSvg("https://elmagd.bondxtech.com/q/k3m9xq");
  assert.match(svg, /^<svg xmlns="http:\/\/www\.w3\.org\/2000\/svg" viewBox="0 0 37 37"/);
  assert.ok(!/script|href|on[a-z]+=/i.test(svg));
  assert.throws(() => qrMatrix("x".repeat(300)), /qr_too_long/);
});

function landing(): { site: ReturnType<typeof siteFor>["site"]; pages: Page[] } {
  const { site, pages } = siteFor("general");
  const home = pages.find((p) => p.slug === "")!;
  pages.push({ slug: "offer-dec", kind: "landing", title: { ar: "عرض", en: "Offer" }, draft: structuredClone(home.draft) });
  pages.push({ slug: "offer-dec-b", kind: "landing", title: { ar: "عرض ب", en: "Offer B" }, draft: structuredClone(home.draft) });
  pages.push({ slug: "teeth-whitening", kind: "landing", title: { ar: "تبييض", en: "Whitening" }, draft: structuredClone(home.draft) });
  return { site, pages };
}

Deno.test("pixel: none configured → no loader, no Meta host in any page", () => {
  const { site, pages } = landing();
  const files = render(site, pages, DATA, { pageCodes: PAGE_CODES });
  assert.equal(file(files, "assets/px.js"), null);
  for (const f of files) assert.ok(!/facebook|px\.js/.test(f.body), f.path);
});

Deno.test("pixel: the allow-listed loader with a numeric id, Meta's hosts in the CSP, never on a health-word page", () => {
  const { site, pages } = landing();
  const files = render(site, pages, DATA, { pageCodes: PAGE_CODES, pixel: { meta: "123456789012345", event: "Contact" } });
  const px = file(files, "assets/px.js")!;
  assert.match(px, /"123456789012345"/);
  assert.match(px, /n\("track","PageView"\)/);
  assert.match(px, /n\("set","autoConfig",!1,id\)/);
  assert.ok(!/content_name|content_category|value|currency/.test(px), "no parameters but the event id");
  const home = file(files, "index.html")!;
  assert.match(home, /<script src="assets\/px\.js" defer><\/script>/);
  assert.ok(/script-src (&#39;|')self(&#39;|') https:\/\/connect\.facebook\.net/.test(home), "Meta's script host in the CSP");
  const risky = file(files, "teeth-whitening/index.html")!;
  assert.ok(!/px\.js|facebook/.test(risky), "a page whose address holds a health word never loads the pixel");
  assert.ok(!/px\.js/.test(file(files, "404.html")!));
  assert.equal(CSP.includes("facebook"), false, "the base policy stays strict");
});

Deno.test("pixel: a bad id, a preview or a health-word subdomain load nothing", () => {
  const { site, pages } = landing();
  for (const meta of ["12ab", "<script>", "1234", "1".repeat(21)]) {
    const files = render(site, pages, DATA, { pixel: { meta } });
    assert.equal(file(files, "assets/px.js"), null, meta);
  }
  assert.equal(file(render(site, pages, DATA, { preview: true, pixel: { meta: "123456789012345" } }), "assets/px.js"), null);
  const dental = { ...site, subdomain: "dental-care" };
  const files = render(dental, pages, DATA, { pixel: { meta: "123456789012345" } });
  assert.ok(!files.some((f) => f.path.endsWith(".html") && /px\.js/.test(f.body)));
});

Deno.test("A / B: variant B is not indexed, points at A and is left out of the sitemap", () => {
  const { site, pages } = landing();
  const files = render(site, pages, DATA, { variants: { "offer-dec-b": "offer-dec" } });
  const b = file(files, "offer-dec-b/index.html")!;
  assert.match(b, /<meta name="robots" content="noindex, nofollow">/);
  assert.match(b, /<link rel="canonical" href="https:\/\/elmagd\.bondxtech\.com\/offer-dec\/">/);
  assert.ok(!/<meta name="robots"/.test(file(files, "offer-dec/index.html")!));
  const map = file(files, "sitemap.xml")!;
  assert.ok(map.includes("/offer-dec/") && !map.includes("/offer-dec-b/"));
});
