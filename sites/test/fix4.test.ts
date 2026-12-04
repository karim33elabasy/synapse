// Fix round 4 (fourth design review, CRITIQUE4): copy bound to the services the clinic sells, no stock photo captioned
// as the clinic, a landing priced by its own service only, H1s built from a service's family name.
import assert from "node:assert/strict";
import { PAGE_TEMPLATES, render, THEME_TEMPLATES } from "../src/index.ts";
import type { SiteData } from "../src/types.ts";
import { DATA_GAPS } from "./fixtures/gaps.ts";
import { DATA_DERMA, DATA_FAMILY } from "./fixtures/verticals.ts";
const FX = { derma: DATA_DERMA, family: DATA_FAMILY };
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

Deno.test("P0-4: on a mixed clinic a landing sells its own service, or a same-specialty check-up price, or none", () => {
  const l = PAGE_TEMPLATES.find((x) => x.key === "p_warm_physio_assessment")!;
  const home = THEME_TEMPLATES.find((t) => t.theme.pack === l.theme)!;
  const hero = (services: unknown[]) => {
    const data = { ...(DATA_GAPS as unknown as SiteData), services } as SiteData;
    const pages = structuredClone([home.pages[0], { slug: l.slug, kind: l.kind, title: l.title, draft: l.draft }]);
    const html = String(render(site(l.theme) as never, pages as never, data).find((f) => f.path === `${l.slug}/index.html`)!.body);
    return { html, first: textOf(mainOf(html).match(/<section\b[\s\S]*?<\/section>/)![0]) };
  };
  const mixed = [{ id: "k", name: { ar: "كشف أطفال" }, price: 400 }, { id: "b", name: { ar: "كشف باطنة" }, price: 500 }];
  // The clinic's physio assessment: its own price, preselected in the form.
  const a = hero([...mixed, { id: "p", name: { ar: "تقييم علاج طبيعي" }, price: 450 }]);
  assert.match(a.first, /450/);
  assert.doesNotMatch(a.first, /500|باطنة|400/);
  assert.match(a.html, /<option value="p" selected/);
  // An unpriced physio session: no price at all — never the internal-medicine or children's check-up.
  const b = hero([...mixed, { id: "s", name: { ar: "جلسة علاج طبيعي" }, price: null }]);
  assert.doesNotMatch(b.first, /500|400|باطنة|أطفال/);
});

Deno.test("P0-5: landing H1s name the sold service by its family name — no doubled qualifiers, no dangling dash", () => {
  // Every landing × every service of the fixtures it can sell: the H1 never holds « — », a «(» or the same word twice
  // in a row («لكل منطقة» after «منطقة صغيرة»).
  const rows: string[] = [];
  const bad: string[] = [];
  const fixtures = [DATA_GAPS, ...Object.values(FX)] as unknown as SiteData[];
  for (const l of PAGE_TEMPLATES.filter((x) => x.kind === "landing")) {
    const home = THEME_TEMPLATES.find((t) => t.theme.pack === l.theme)!;
    for (const data of fixtures) for (const sv of data.services) {
      const pg = { ...(l.draft.page as object), sells_service: sv.id };
      const pages = structuredClone([home.pages[0], { slug: l.slug, kind: l.kind, title: l.title, draft: { ...l.draft, page: pg } }]);
      const html = String(render(site(l.theme) as never, pages as never, data).find((f) => f.path === `${l.slug}/index.html`)!.body);
      const h1 = textOf(html.match(/<h1[\s\S]*?<\/h1>/)![0]).trim();
      rows.push(`${l.key} · ${sv.name.ar} → ${h1}`);
      const w = h1.replace(/[.،,:]/g, " ").split(/\s+/).filter(Boolean);
      if (/ [—–] |\(/.test(h1) || /منطقة.*لكل منطقة|area.*per area/.test(h1) || w.some((x, i) => i > 0 && x === w[i - 1])) bad.push(`${l.key} · ${sv.name.ar}: ${h1}`);
    }
  }
  if (Deno.env.get("H1_TABLE")) console.log(rows.join("\n"));
  assert.deepEqual(bad, []);
});

Deno.test("P1-6: starter photos fit the clinic — no face in a hero, no adult-only scene on a children's page, nothing retired", async () => {
  const rows = (await import("../src/library/starter-photos.json", { with: { type: "json" } })).default.photos as { id: string; url: string; face?: boolean; audience?: string; people?: boolean; retired?: string }[];
  const byUrl = new Map(rows.map((r) => [r.url.split("/").pop()!, r]));
  const bad: string[] = [];
  const kids = { ...(DATA_FAMILY as unknown as SiteData), doctors: [DATA_FAMILY.doctors[0]], services: DATA_FAMILY.services.slice(0, 2) } as SiteData;
  for (const t of THEME_TEMPLATES) for (const data of [DATA_GAPS as unknown as SiteData, DATA_DERMA as unknown as SiteData, kids]) {
    const ped = data === kids;
    for (const f of render(site(String(t.theme.pack)) as never, structuredClone(t.pages) as never, data).filter((x) => x.path.endsWith("index.html"))) {
      const secs = mainOf(String(f.body)).match(/<section\b[\s\S]*?<\/section>/g) ?? [];
      secs.forEach((sec, i) => {
        for (const m of sec.matchAll(/images\.unsplash\.com\/(photo-[0-9a-f-]+)/g)) {
          const r = byUrl.get(m[1]);
          if (!r) continue;
          if (r.retired) bad.push(`${t.key} ${f.path}: retired ${r.id}`);
          if (i === 0 && sec.includes("<h1") && r.face) bad.push(`${t.key} ${f.path}: a face in the hero ${r.id}`);
          if (ped && r.people && r.audience === "adult") bad.push(`${t.key} ${f.path}: adult-only scene on a children's clinic ${r.id}`);
        }
      });
    }
  }
  assert.deepEqual([...new Set(bad)].slice(0, 20), []);
});

Deno.test("P1-10: a section listing doctors speaks for the doctors listed — a specialty line only when they all share it", () => {
  const warm = THEME_TEMPLATES.find((x) => x.theme.pack === "warm")!;
  const heads = (mixed: boolean) => {
    const d = structuredClone(DATA_FAMILY) as unknown as SiteData;
    if (!mixed) d.doctors = d.doctors.filter((x) => /أطفال/.test(JSON.stringify(x)));
    const pages = structuredClone(warm.pages) as { draft: { page?: Record<string, unknown> } }[];
    pages[0].draft.page = { ...(pages[0].draft.page ?? {}), vertical: "pediatrics" };
    const home = String(render(site("warm") as never, pages as never, d).find((f) => f.path === "index.html")!.body);
    return [...mainOf(home).matchAll(/<h2[\s\S]*?<\/h2>/g)].map((m) => textOf(m[0])).join(" / ");
  };
  assert.match(heads(false), /دكاترة الأطفال/);
  assert.doesNotMatch(heads(true), /دكاترة الأطفال/);
});

Deno.test("P1-7: a row that loses its photo column closes up; an hours-only branch is a compact row", () => {
  const noir = THEME_TEMPLATES.find((x) => x.theme.pack === "noir")!;
  const html = mainOf(String(render(site("noir") as never, structuredClone(noir.pages) as never, DATA_GAPS as never).find((f) => f.path === "index.html")!.body));
  const visit = html.slice(html.indexOf('id="visit"'));
  assert.match(visit, /class="rw l-1 [^"]*rw-n/);
  for (const card of visit.match(/<article class="br-card[\s\S]*?<\/article>/g) ?? []) assert.match(card, /class="line"/, "a full card has an address or phone");
});

Deno.test("P1-9: a doctor card without a portrait carries the monogram plate; three or more snap on phones", () => {
  const warm = THEME_TEMPLATES.find((x) => x.theme.pack === "warm")!;
  const html = mainOf(String(render(site("warm") as never, structuredClone(warm.pages) as never, DATA_FAMILY as never).find((f) => f.path === "index.html")!.body));
  const cards = html.match(/<article class="dr-tc[\s\S]*?<\/article>/g) ?? [];
  assert.ok(cards.length >= 3);
  for (const c of cards) assert.match(c, /class="av"><span class="plate pl-mono sm"/);
  assert.match(html, /class="dr-text dn-\d snap-m"/);
});

Deno.test("P1-11: «a clear price» lines need a price on the page itself", () => {
  // The Bold CTA strip on a landing whose package has no price: the neutral line, never «سعر واضح».
  const l = PAGE_TEMPLATES.find((x) => x.key === "p_bold_skin")!;
  const home = THEME_TEMPLATES.find((t) => t.theme.pack === "bold")!;
  const pages = structuredClone([home.pages[0], { slug: l.slug, kind: l.kind, title: l.title, draft: l.draft }]);
  const html = String(render(site("bold") as never, pages as never, DATA_DERMA as never).find((f) => f.path === `${l.slug}/index.html`)!.body);
  assert.doesNotMatch(html, /class="of-big"/, "this fixture: the package has no price");
  // Fix round 5 (CRITIQUE5 P1-5, owner's decision): the price-free box shows the clinic's own skin check-up price.
  assert.match(textOf(mainOf(html)), /اسأل عن سعر الباقة كشف جلدية 500/);
  assert.doesNotMatch(textOf(mainOf(html)), /سعر واضح/);
});

Deno.test("P1-13/14: the doctors page has one H1 and no stutter of doctor / booking headings; no empty column", () => {
  for (const pack of ["clinical", "warm", "noir"]) {
    const t = THEME_TEMPLATES.find((x) => x.theme.pack === pack)!;
    const files = render(site(pack) as never, structuredClone(t.pages) as never, DATA_FAMILY as never);
    const docs = mainOf(String(files.find((f) => f.path === "doctors/index.html")!.body));
    assert.equal((docs.match(/<h1\b/g) ?? []).length, 1, pack);
    assert.ok((docs.match(/<h2\b/g) ?? []).length <= 2, `${pack}: ${(docs.match(/<h2\b/g) ?? []).length} h2 on the doctors page`);
    for (const f of files.filter((x) => x.path.endsWith("index.html"))) assert.doesNotMatch(String(f.body), /<div class="cl[^"]*"><\/div>/, `${pack} ${f.path}`);
  }
});
