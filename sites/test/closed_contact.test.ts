// QA2 F40: the "requests are paused" line of the form must not send visitors to a phone or WhatsApp that is not set.
import assert from "node:assert/strict";
import { render, THEME_TEMPLATES } from "../src/index.ts";
import type { SiteData } from "../src/types.ts";
import { DATA } from "./fixtures/elmagd.ts";

const site = { subdomain: "hala", default_lang: "ar", extra_langs: [], theme: { pack: "warm" }, settings: {} };
function closedLines(data: SiteData, lang: "ar" | "en"): string[] {
  const out: string[] = [];
  const t = THEME_TEMPLATES.find((x) => x.key === "warm_home")!;
  const s = { ...site, default_lang: lang };
  for (const f of render(s as never, structuredClone(t.pages) as never, data)) {
    for (const m of String(f.body).matchAll(/<div class="f-closed" hidden><p>([^<]*)<\/p>/g)) out.push(m[1]);
  }
  return out;
}
const strip = (d: SiteData): SiteData => ({ ...d, phone: null, whatsapp: null, branches: d.branches.map((b) => ({ ...b, phone: null })) });

Deno.test("F40: with no phone and no WhatsApp the paused line does not say call us", () => {
  const none = strip(DATA);
  for (const lang of ["ar", "en"] as const) {
    const lines = closedLines(none, lang);
    assert.ok(lines.length > 0, lang);
    for (const l of lines) assert.doesNotMatch(l, /اتصل|راسلنا|Call us|WhatsApp/, `${lang}: ${l}`);
  }
});

Deno.test("F40: phone only says call us; WhatsApp only says write; both says both", () => {
  const phoneOnly = { ...strip(DATA), phone: "+201001234567" };
  const waOnly = { ...strip(DATA), whatsapp: "+201001234567" };
  assert.match(closedLines(phoneOnly, "en")[0], /^Online requests are paused\. Call us\.$/);
  assert.match(closedLines(waOnly, "en")[0], /^Online requests are paused\. Write to us on WhatsApp\.$/);
  assert.match(closedLines(DATA, "en")[0], /Call us or write on WhatsApp/);
  assert.match(closedLines(phoneOnly, "ar")[0], /اتصل بنا\.$/);
  assert.match(closedLines(waOnly, "ar")[0], /راسلنا على واتساب\.$/);
});
