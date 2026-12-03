// Fix round 4 (fourth design review, CRITIQUE4): copy bound to the services the clinic sells, no stock photo captioned
// as the clinic, a landing priced by its own service only, H1s built from a service's family name.
import assert from "node:assert/strict";
import { PAGE_TEMPLATES, render, THEME_TEMPLATES } from "../src/index.ts";
import type { SiteData } from "../src/types.ts";
import { DATA_GAPS } from "./fixtures/gaps.ts";
import { unboundServiceLines } from "../src/library/audit.ts";

const site = (pack: string) => ({ subdomain: "hala", default_lang: "ar", extra_langs: [], theme: { pack }, settings: { show_prices: true } });
const textOf = (html: string) => html.replace(/<script[\s\S]*?<\/script>/g, "").replace(/<style[\s\S]*?<\/style>/g, "").replace(/<[^>]+>/g, " ").replace(/&[a-z]+;|&#\d+;/g, " ").replace(/\s+/g, " ");
const mainOf = (html: string) => html.slice(html.indexOf("<main"), html.indexOf("</main>"));

Deno.test("P0-2: every library line that names a treatment is bound to the clinic selling it; a landing for one it lacks is held", () => {
  const out = [...new Set(unboundServiceLines().map((l) => `${l.where} ${l.path} [${l.tags}] «${l.text}»`))];
  assert.deepEqual(out.slice(0, 30), [], `${out.length} unbound treatment lines`);
  // Rendered: Noir and Atelier on a dental clinic without veneers say nothing about veneers / Hollywood; with a veneers
  // service the Noir hero says it; the Hollywood landing is published only for a clinic that sells veneers.
  const noVeneers = DATA_GAPS as unknown as SiteData;
  const withVeneers = { ...noVeneers, services: [...noVeneers.services, { id: "vv", name: { ar: "فينير — للسنة" }, price: 4500 }] } as SiteData;
  for (const pack of ["noir", "atelier"]) {
    const t = THEME_TEMPLATES.find((x) => x.theme.pack === pack)!;
    for (const f of render(site(pack) as never, structuredClone(t.pages) as never, noVeneers).filter((x) => x.path.endsWith("index.html"))) {
      assert.doesNotMatch(textOf(mainOf(String(f.body))), /هوليوود|فينير|عيادة تجميل/, `${pack} ${f.path}`);
    }
  }
  const noir = THEME_TEMPLATES.find((x) => x.theme.pack === "noir")!;
  const home = String(render(site("noir") as never, structuredClone(noir.pages) as never, withVeneers).find((f) => f.path === "index.html")!.body);
  assert.match(textOf(mainOf(home).match(/<h1[\s\S]*?<\/h1>/)![0]), /هوليوود/);
  const l = PAGE_TEMPLATES.find((x) => x.key === "p_noir_hollywood")!;
  const pages = [noir.pages[0], { slug: l.slug, kind: l.kind, title: l.title, draft: l.draft }];
  assert.ok(!render(site("noir") as never, structuredClone(pages) as never, noVeneers).some((f) => f.path === `${l.slug}/index.html`), "held without veneers");
  assert.ok(render(site("noir") as never, structuredClone(pages) as never, withVeneers).some((f) => f.path === `${l.slug}/index.html`), "published with veneers");
});
