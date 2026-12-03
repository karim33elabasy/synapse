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

Deno.test("P0-3: a starter photo is never captioned or framed as the clinic, a branch or the team", () => {
  // Every template page on a clinic with no uploads: no section that shows a starter photo (hotlinked Unsplash) and has
  // no h1 carries a short line naming the clinic / branch / team. With the clinic's own upload, the caption shows.
  const claim = /(^|\s|·)(العيادة|الفريق|فريقنا|عيادتنا|فرع)(\s|·|،|$)/;
  const bad: string[] = [];
  for (const t of THEME_TEMPLATES) {
    for (const f of render(site(String(t.theme.pack)) as never, structuredClone(t.pages) as never, DATA_GAPS as never).filter((x) => x.path.endsWith("index.html"))) {
      for (const sec of mainOf(String(f.body)).match(/<section\b[\s\S]*?<\/section>/g) ?? []) {
        if (!sec.includes("images.unsplash.com") || sec.includes("<h1")) continue;
        for (const m of sec.matchAll(/>([^<>]{2,60})</g)) if (claim.test(m[1].trim())) bad.push(`${t.key} ${f.path}: «${m[1].trim()}»`);
      }
    }
  }
  assert.deepEqual(bad, []);
  // The Noir photo band («العيادة · {branch}»): hidden over the starter photo, shown over the clinic's own upload.
  const noir = THEME_TEMPLATES.find((x) => x.theme.pack === "noir")!;
  const withOwn = (own: boolean) => {
    const pages = structuredClone(noir.pages) as { slug: string; draft: { sections: Record<string, unknown>[] } }[];
    const band = pages[0].draft.sections.find((x) => (x.props as Record<string, unknown>)?.anchor === "studio")!;
    const img = JSON.stringify(band).match(/"type":"image"/) ? band : null;
    const set = (n: Record<string, unknown>): void => {
      if (n.type === "image" && own) { const { by_vertical: _b, stock: _s, ...rest } = n.props as Record<string, unknown>; n.props = { ...rest, src: "/media/0123456789abcdef0123456789abcdef.webp" }; }
      for (const c of (n.children as Record<string, unknown>[] | undefined) ?? []) set(c);
    };
    if (img) set(img);
    const html = String(render(site("noir") as never, pages as never, DATA_GAPS as never).find((f) => f.path === "index.html")!.body);
    return textOf(mainOf(html));
  };
  assert.doesNotMatch(withOwn(false), /العيادة · /);
  assert.match(withOwn(true), /العيادة · /);
});
