// Spec 024 "sites more": testimonials and before / after (T040) and the consent check before publishing.
// Run: `npm test` (deno test --allow-read test/).

import assert from "node:assert/strict";
import { consentGaps, render, validateSite } from "../src/index.ts";
import type { OutputFile } from "../src/index.ts";
import { DATA, siteFor } from "./fixtures/elmagd.ts";

const file = (files: OutputFile[], path: string) => files.find((x) => x.path === path)!.body;
const IMG_A = "/media/0123456789abcdef0123456789abcdef.webp";
const IMG_B = "/media/fedcba9876543210fedcba9876543210.jpg";
const CONSENT = "6f1c1e8a-2b4d-4c3e-9f00-1234567890ab";

function withSections() {
  const { site, pages } = siteFor("dental");
  const home = pages.find((p) => p.slug === "")!;
  home.draft.sections.unshift(
    { id: "t1", type: "testimonials", version: 1, content: {
      title: { ar: "قالوا عنا" },
      items: [
        { text: { ar: "خدمة ممتازة <script>alert(1)</script>" }, name: "م. أ", consented: true },
        { text: { ar: "لم يوافق بعد" }, name: "سارة", consented: false },
      ],
    } },
    { id: "b1", type: "before_after", version: 1, content: {
      title: { ar: "قبل وبعد" },
      pairs: [{ before: IMG_A, after: IMG_B, caption: { ar: "تبييض" }, consent: CONSENT }, { before: IMG_A, after: IMG_B }],
    } },
  );
  return { site, pages };
}

Deno.test("testimonials and before / after: schema accepts them; names are first names or initials only", () => {
  const { site, pages } = withSections();
  assert.deepEqual(validateSite(site, pages).errors, []);
  const t = pages[0].draft.sections.find((s) => s.type === "testimonials")!;
  const items = t.content.items as Record<string, unknown>[];
  for (const bad of ["01001234567", "Mona 2", "a@b.c", "٠١٠", "x".repeat(21)]) {
    items[0].name = bad;
    const codes = validateSite(site, pages).errors.map((e) => e.code);
    assert.ok(codes.includes("not_a_name") || codes.includes("too_long"), bad);
  }
  items[0].name = "م. أ";
  items[0].phone = "0100";
  assert.ok(validateSite(site, pages).errors.some((e) => e.code === "unknown_field"));
  delete items[0].phone;
  const b = pages[0].draft.sections.find((s) => s.type === "before_after")!;
  (b.content.pairs as Record<string, unknown>[])[0].consent = "not-a-uuid";
  assert.ok(validateSite(site, pages).errors.some((e) => e.code === "bad_consent"));
  (b.content.pairs as Record<string, unknown>[])[0].before = "https://evil.example/a.webp";
  assert.ok(validateSite(site, pages).errors.some((e) => e.code === "bad_image"));
});

Deno.test("consent check names every item that may not be published", () => {
  const { pages } = withSections();
  const gaps = consentGaps(pages, []);
  assert.deepEqual(gaps.map((g) => `${g.section}#${g.item}:${g.code}`), [
    "t1#2:consent_missing", "b1#1:consent_unknown", "b1#2:consent_missing",
  ]);
  assert.deepEqual(consentGaps(pages, [CONSENT]).map((g) => `${g.section}#${g.item}`), ["t1#2", "b1#2"]);
});

Deno.test("the page shows consented items only, escaped, and never the consent id", () => {
  const { site, pages } = withSections();
  const html = file(render(site, pages, DATA), "index.html");
  assert.ok(html.includes("خدمة ممتازة &lt;script&gt;"));
  assert.ok(!html.includes("<script>alert(1)"));
  assert.ok(html.includes("م. أ"));
  assert.ok(!html.includes("لم يوافق بعد"));
  assert.ok(html.includes(`<img src="${IMG_A}" alt="قبل"`));
  assert.ok(!html.includes(CONSENT));
  assert.equal((html.match(/class="ba"/g) ?? []).length, 1);
});
