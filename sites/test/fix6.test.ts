// Fix round 6 (sixth design review, CRITIQUE6): no photo twice on a page; doctors pages, Clinical home, small items.
import assert from "node:assert/strict";
import { PAGE_TEMPLATES, render, THEME_TEMPLATES } from "../src/index.ts";
import type { SiteData } from "../src/types.ts";
import { DATA_GAPS } from "./fixtures/gaps.ts";
import { DATA_DERMA, DATA_FAMILY, DATA_THIN_DERMA } from "./fixtures/verticals.ts";

const site = (pack: string) => ({ subdomain: "hala", default_lang: "ar", extra_langs: [], theme: { pack }, settings: { show_prices: true } });
const FX: Record<string, SiteData> = { dental: DATA_GAPS as unknown as SiteData, derma: DATA_DERMA, family: DATA_FAMILY, thin: DATA_THIN_DERMA };

Deno.test("P1-2: no photo shows twice on one page (every theme site and landing × every fixture)", () => {
  const bad: string[] = [];
  for (const t of THEME_TEMPLATES) for (const [fn, d] of Object.entries(FX)) {
    const sets = [t.pages, ...PAGE_TEMPLATES.filter((l) => l.theme === t.theme.pack).map((l) => [t.pages[0], { slug: l.slug, kind: l.kind, title: l.title, draft: l.draft }])];
    for (const pages of sets) for (const f of render(site(String(t.theme.pack)) as never, structuredClone(pages) as never, d)) {
      const srcs = [...String(f.body).matchAll(/<img\b[^>]*\ssrc="([^"?]+)/g)].map((m) => m[1]);
      const seen = new Set<string>();
      for (const x of srcs) if (seen.has(x)) bad.push(`${t.key} ${fn} ${f.path}: ${x}`); else seen.add(x);
    }
  }
  assert.deepEqual([...new Set(bad)], []);
});

Deno.test("P1-3: doctors pages — the face-less spotlight carries its monogram plate, the closing booking block a heading", () => {
  for (const key of ["warm_home", "clinical_home", "noir_home"]) {
    const t = THEME_TEMPLATES.find((x) => x.key === key)!;
    const html = String(render(site(String(t.theme.pack)) as never, structuredClone(t.pages) as never, key === "warm_home" ? DATA_FAMILY : FX.dental).find((f) => f.path === "doctors/index.html")!.body);
    assert.match(html, /class="dr-spot no-ph"[^>]*><span class="sp-mono"/, key);
    assert.match(html, /<h2[^>]*>احجز مع[\s\S]{0,200}?دكتورك/, key);
    assert.doesNotMatch(html, /<p class="who"><b>/, key);
  }
});
