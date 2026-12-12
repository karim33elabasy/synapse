// Spec 026 · the design language: themes, fonts, widgets in every theme with full and empty data, escaping, numerals,
// starter photos, art plates, the AI's hard design pass, size budgets and the SQL seed.
import assert from "node:assert/strict";
import {
  DESIGNS, fontBytes, FONT_FAMILIES, isStock, LIBRARY_ALL, NODES, plateHtml, render, rolesOf, stockError, THEME_KEYS, THEME_TEMPLATES, THEMES,
  themeKeyOf, validateSite,
} from "../src/index.ts";
import type { Node } from "../src/index.ts";
import { CSS3 } from "../src/css3.ts";
import { contrastOf } from "../src/themes/color.ts";
import { designLint } from "../src/ai2.ts";
import { DATA } from "./fixtures/elmagd.ts";

const SITE = (pack: string, extra: Record<string, unknown> = {}) => ({ subdomain: "elmagd", default_lang: "ar", extra_langs: ["en"], theme: { pack, ...extra }, settings: { show_prices: true } });
const PRIVACY = { slug: "privacy", kind: "page", title: {}, draft: { schema: 2, sections: [] } };
const file = (fs: { path: string; body: string }[], p: string) => fs.find((f) => f.path === p)!.body;
const one = (item: Node): Node => ({ id: "s1", type: "section", children: [{ id: "r1", type: "row", props: { layout: "1" }, children: [{ id: "c1", type: "column", children: [item] }] }] });
const EMPTY = { clinic: { name: { ar: "ع" }, logo_url: null, brand: null }, phone: null, whatsapp: null, show_prices: false, currency: null, branches: [], doctors: [], services: [] };
const THIN = { ...structuredClone(DATA), phone: null, services: DATA.services.slice(0, 2), doctors: DATA.doctors.slice(0, 1), branches: DATA.branches.slice(1) };

Deno.test("themes: five, each compiles to tokens + fonts + its own stylesheet; fonts ≤ 150 KB per page", () => {
  assert.deepEqual([...THEME_KEYS], ["atelier", "clinical", "warm", "bold", "noir"]);
  for (const k of THEME_KEYS) {
    const t = THEMES[k];
    assert.ok(fontBytes(t) <= 150 * 1024, `${k}: ${fontBytes(t)} font bytes`);
    assert.ok(t.preload.length <= 2, "≤ 2 preloaded files");
    const css = file(render(SITE(k), [{ slug: "", kind: "home", title: {}, draft: { schema: 2, sections: [] } }, PRIVACY] as never, DATA), "assets/site.css");
    for (const v of ["--bg:", "--ink:", "--brand:", "--f-head:", "--fs-display:", "--r-arch:", "--pad-airy:", "@font-face", `.th-${k} `]) assert.ok(css.includes(v), `${k} ${v}`);
    assert.ok(t.css.split("\n").filter(Boolean).every((l) => l.startsWith(`.th-${k}`) || l.startsWith(`html:lang(`)), `${k}: theme rules are scoped`);
  }
  // Every font file the registry names exists with that size (the budget counts real bytes).
  for (const fam of Object.values(FONT_FAMILIES)) for (const f of fam.files) {
    assert.equal(Deno.statSync(new URL(`../fonts/v3/${f.file}`, import.meta.url)).size, f.bytes, f.file);
  }
});

Deno.test("themes: a clinic's colour is fitted into the roles — readable buttons, tinted neutrals, never a pastel fill", () => {
  for (const k of THEME_KEYS) {
    for (const brand of [null, "#0f766e", "#ffe066", "#e11d48", "#7e22ce", "#111111", "#a3e635", "#1d4ed8"]) {
      const r = rolesOf(THEMES[k], brand, null);
      assert.ok(contrastOf(r["btn-ink"], r["btn-bg"]) >= 4.5, `${k} ${brand}: button text ${contrastOf(r["btn-ink"], r["btn-bg"])}`);
      assert.ok(contrastOf(r.ink, r.bg) >= 7, `${k} ${brand}: body text`);
      assert.ok(contrastOf(r.muted, r.bg) >= 4.5, `${k} ${brand}: muted text`);
      assert.ok(contrastOf(r["brand-text"], r.bg) >= 4.5, `${k} ${brand}: links`);
    }
  }
  // Old sites: style → theme (classic → Clinical, the default; bold / landing → Bold); an explicit pack wins.
  assert.equal(themeKeyOf({ style: "classic" }), "clinical");
  assert.equal(themeKeyOf({ style: "landing" }), "bold");
  assert.equal(themeKeyOf({ pack: "noir", style: "classic" }), "noir");
  assert.equal(themeKeyOf(undefined), "clinical");
});

Deno.test("design language CSS: logical properties only (RTL-first), no brand gradients, reduced motion turns motion off", () => {
  const all = CSS3 + THEME_KEYS.map((k) => THEMES[k].css).join("");
  assert.ok(!/(^|[;{\s])(margin|padding|border)-(left|right)\s*:|[;{]\s*(left|right)\s*:|text-align:(left|right)/.test(all), "no physical left / right");
  assert.ok(!/linear-gradient\([^)]*var\(--brand\)[^)]*var\(--accent\)/.test(all), "no brand → accent gradient");
  assert.ok(all.includes("@media (prefers-reduced-motion:reduce)"));
});

Deno.test("templates: one per theme, valid, deterministic, under the page budget, with a phone action bar and one centred section", () => {
  assert.equal(THEME_TEMPLATES.length, 10);
  assert.deepEqual(THEME_TEMPLATES.slice(0, 5).map((t) => t.theme.pack), [...THEME_KEYS], "each theme's home template first");
  assert.equal(new Set(THEME_TEMPLATES.map((t) => t.key)).size, THEME_TEMPLATES.length);
  for (const t of THEME_TEMPLATES) {
    const site = SITE(String(t.theme.pack));
    assert.deepEqual(validateSite(site, t.pages).errors, [], t.key);
    const a = render(site, structuredClone(t.pages), DATA);
    assert.deepEqual(a, render(site, structuredClone(t.pages), DATA), "same bytes");
    const html = file(a, "index.html");
    const css = file(a, "assets/site.css") + (a.find((f) => f.path === "assets/pg.css")?.body ?? "");
    const js = a.filter((f) => f.path.endsWith(".js")).reduce((n, f) => n + f.body.length, 0);
    assert.ok(html.length + css.length + js <= 200 * 1024, `${t.key}: ${html.length + css.length + js} bytes`);
    assert.ok(html.includes('class="dock'), `${t.key}: phone action bar`);
    const home = t.pages[0].draft as { sections: Node[] };
    const centred = home.sections.filter((s) => JSON.stringify(s).includes('"align":"center"'));
    assert.ok(centred.length <= 1, `${t.key}: ${centred.length} centred sections`);
    assert.ok(!/<h1[^>]*>[^]*?<\/h1>[^]*<h1/.test(html), "one h1");
    // Starter photos are credited and allowed by the page's own policy only.
    if (html.includes("images.unsplash.com/photo-")) {
      assert.ok(html.includes('class="photo-credits"') && html.includes("Unsplash"));
      assert.ok(a.find((f) => f.path === "index.html")!.frames?.includes("unsplash"));
      assert.ok(html.includes("data: https://images.unsplash.com"), "the page's own CSP allows the host");
    }
    assert.ok(!file(a, "privacy/index.html").includes("images.unsplash.com"), "no Unsplash host on a page without starter photos");
  }
});

Deno.test("every widget and element renders in every theme with full, thin and empty data (never throws, stays valid)", () => {
  const props: Record<string, Record<string, unknown>> = {
    services: { variant: "bento", installments: { ar: "تقسيط · valU" } }, doctors: { variant: "spotlight", quote: { ar: "كلام الطبيب" }, creds: [{ text: { ar: "زمالة" } }] },
    offer: { title: { ar: "عرض" }, old_price: 999999, sticker: { ar: "-40%" }, until: "2027-12-31", countdown: true },
    testimonials: { variant: "google_strip", rating: "4.9", items: [{ text: { ar: "ممتاز" }, name: "م", consented: true }] },
    stats: { variant: "proof", items: [{ kind: "doctors" }, { kind: "custom", text: { ar: "4.9" }, stars: true }] },
    faq: { items: [{ question: { ar: "س" }, answer: { ar: "ج" } }] }, insurance: { variant: "marquee", items: [{ name: { ar: "شركة" } }] },
    image: { plate: "rings" }, eyebrow: { text: { ar: "الخدمات" }, number: 1 }, callout: { label: { ar: "ميعاد" }, value: { ar: "النهارده" }, dot: true },
    heading: { text: { ar: "ابتسامة {accent:متصمّمة} | **بهدوء**" }, level: "h1" },
  };
  const skip = new Set(["section", "row", "column", "code", "header", "footer"]);
  for (const k of THEME_KEYS) {
    for (const data of [DATA, THIN, EMPTY]) {
      for (const [type, def] of Object.entries(NODES)) {
        if (skip.has(type)) continue;
        for (const variant of [undefined, ...(def.props.variant && "values" in def.props.variant ? (def.props.variant as { values: string[] }).values : [])]) {
          const p = { ...structuredClone(def.defaults), ...(props[type] ?? {}), ...(variant ? { variant } : {}) };
          const page = [{ slug: "", kind: "home", title: {}, draft: { schema: 2, sections: [one({ id: "w1", type, props: p })] } }, PRIVACY];
          const v = validateSite(SITE(k), page as never);
          assert.ok(v.ok, `${k} ${type} ${variant}: ${JSON.stringify(v.errors.slice(0, 2))}`);
          const html = file(render(SITE(k), page as never, data as never), "index.html");
          assert.ok(html.includes("</html>"), `${k} ${type} ${variant}`);
        }
      }
    }
  }
});

Deno.test("escaping holds in the new widgets and elements (headings with accents, eyebrows, callouts, offers, FAQ JSON-LD)", () => {
  const X = `<script>alert(1)</script>"'&`;
  const t = { ar: X, en: X };
  const items: Node[] = [
    { id: "a1", type: "heading", props: { text: { ar: `{accent:${X}} | **${X}**`, en: X }, level: "h1" } },
    { id: "a2", type: "eyebrow", props: { text: t } }, { id: "a3", type: "callout", props: { label: t, value: t, sub: t } },
    { id: "a4", type: "offer", props: { title: t, sticker: { ar: "<b>", en: "<b>" }, installments: t } },
    { id: "a5", type: "faq", props: { items: [{ question: t, answer: t }] } },
    { id: "a6", type: "doctors", props: { variant: "spotlight", quote: t, signature: t, creds: [{ text: t }] } },
    { id: "a7", type: "services", props: { variant: "bento", installments: t } },
  ];
  const evil = structuredClone(DATA);
  evil.services[0].name = { ar: X, en: X };
  evil.doctors[0].name = { ar: X, en: X };
  for (const k of THEME_KEYS) {
    const page = [{ slug: "", kind: "home", title: {}, draft: { schema: 2, sections: items.map((x) => one(x)).map((s, i) => ({ ...s, id: "s" + i, children: [{ ...s.children![0], id: "r" + i, children: [{ ...s.children![0].children![0], id: "c" + i }] }] })) } }, PRIVACY];
    const html = file(render(SITE(k), page as never, evil), "index.html");
    assert.ok(!html.includes("<script>alert"), k);
    assert.ok(!/<script type="application\/ld\+json">[^<]*<\/script>[^]*<script>/.test(html));
    const ld = html.match(/<script type="application\/ld\+json">([^<]*)<\/script>/)?.[1] ?? "";
    assert.ok(!ld.includes("<") && !ld.includes(">"), "JSON-LD cannot close its script");
  }
});

Deno.test("numerals: Western by default, Arabic-Indic when the site chooses them (Arabic pages only; phones untouched)", () => {
  const t = THEME_TEMPLATES[0];
  const west = file(render(SITE("atelier"), structuredClone(t.pages), DATA), "index.html");
  const arab = render(SITE("atelier", { numerals: "arab" }), structuredClone(t.pages), DATA);
  assert.ok(west.includes(">300 ج.م<") && !west.includes("٣٠٠"));
  assert.ok(file(arab, "index.html").includes("٣٠٠ ج.م"), "prices");
  assert.ok(file(arab, "index.html").includes("+201001234567"), "phones stay as dialled");
  assert.ok(file(arab, "en/index.html").includes(">300 EGP<") || !file(arab, "en/index.html").includes("٣٠٠"), "English pages keep Western digits");
  assert.ok(!validateSite(SITE("atelier", { numerals: "roman" }), t.pages).ok);
  assert.ok(!validateSite(SITE("purple"), t.pages).ok);
});

Deno.test("starter photos: strict Unsplash references, hotlinked with srcset; art plates are deterministic and decorative", () => {
  const ok = { provider: "unsplash", id: "XJptUS8nbhs", url: "https://images.unsplash.com/photo-1598256989800-fe5f95da9787", author: "A", author_url: "https://unsplash.com/@a", source_url: "https://unsplash.com/photos/x-XJptUS8nbhs" };
  assert.ok(isStock(ok));
  for (const bad of [{ ...ok, url: "https://evil.com/photo-1" }, { ...ok, url: "javascript:alert(1)" }, { ...ok, author: "<b>" }, { ...ok, author_url: "https://unsplash.com.evil.com/@a" }, { ...ok, extra: 1 }, { ...ok, provider: "pexels" }]) {
    assert.ok(stockError(bad), JSON.stringify(bad));
  }
  const html = file(render(SITE("clinical"), [{ slug: "", kind: "home", title: {}, draft: { schema: 2, sections: [one({ id: "i1", type: "image", props: { stock: ok, alt: { ar: "كرسي", en: "Chair" } }, style: { desktop: { ar: "4:5" } } })] } }, PRIVACY] as never, DATA), "index.html");
  assert.ok(html.includes("srcset=\"https://images.unsplash.com/photo-1598256989800-fe5f95da9787?w=480&amp;h=600&amp;fit=crop"));
  assert.ok(html.includes('width="1600" height="2000"'));
  assert.equal(plateHtml("arch", "a/b"), plateHtml("arch", "a/b"));
  assert.notEqual(plateHtml("rings", "a/b"), plateHtml("rings", "a/c"));
  assert.ok(plateHtml("mono", "x", "<").includes('aria-hidden="true"') && plateHtml("mono", "x", "<").includes("&lt;"));
  // Every design's starter photo is in the reviewed manifest.
  const manifest = JSON.parse(Deno.readTextFileSync(new URL("../src/library/starter-photos.json", import.meta.url))).photos.map((x: { id: string }) => x.id);
  for (const m of JSON.stringify(LIBRARY_ALL.map((e) => e.section)).matchAll(/"provider":"unsplash","id":"([^"]+)"/g)) assert.ok(manifest.includes(m[1]), m[1]);
});

Deno.test("AI hard design pass: gradients, glows, centred-everything, badge above heading and icon circles are stripped", () => {
  const sec = (id: string, center: boolean): Node => ({ id, type: "section", style: { desktop: { bg: { grad: { from: "primary", to: "accent", angle: 135 } }, ...(center ? { align: "center" } : {}) }, cls: ["glow"] }, children: [
    { id: id + "r", type: "row", props: { layout: "1" }, children: [{ id: id + "c", type: "column", children: [
      { id: id + "b", type: "badge", props: { text: { ar: "جديد" } } }, { id: id + "h", type: "heading", props: { text: { ar: "عنوان" } } },
      { id: id + "i", type: "icon", props: { name: "tooth", shape: "circle" } }] }] }] });
  const notes: { path: string; code: string }[] = [];
  const out = designLint([sec("a", true), sec("b", true), sec("c", true)], notes as never);
  const j = JSON.stringify(out);
  assert.ok(!j.includes('"grad"') && !j.includes('"glow"') && !j.includes('"type":"badge"') && !j.includes('"shape":"circle"'));
  assert.equal((j.match(/"align":"center"/g) ?? []).length, 1, "one centred section is kept (the last)");
  for (const c of ["design_gradient", "design_glow", "design_centred", "design_badge_eyebrow", "design_icon_circle"]) assert.ok(notes.some((n) => n.code === c), c);
});

Deno.test("SQL: the design-language seed is in sync with the library and templates, and non-destructive", async () => {
  const { generatedSqlDesign } = await import("../build_sql.ts");
  const dir = new URL("../../supabase/migrations/", import.meta.url);
  // The latest design seed (a new migration per library batch; applied ones are never edited).
  const seed = await Deno.readTextFile(new URL("20270509010100_design_library_seed_v7.sql", dir));
  // Spec 030: the catalogue (node types, layouts) moved on in 20270550100100_builder_freedom_catalog.sql (two new
  // elements; test/v2.test.ts checks that file); the library and templates part of the seed is compared here.
  const lib = (x: string) => x.slice(x.indexOf("insert into public.site_library")).trimEnd();
  assert.ok(seed.includes("insert into public.site_library") && lib(seed) === lib(generatedSqlDesign()), "regenerate: deno run --allow-read build_sql.ts design");
  for (const f of ["20270501010000_design_language_schema.sql", "20270501010100_design_language_seed.sql", "20270503010100_design_library_seed.sql", "20270504010100_design_library_seed_v2.sql", "20270504010000_design_fix_proof.sql", "20270505010000_design_fix2_proof_promises.sql", "20270505010100_design_library_seed_v3.sql", "20270506010000_design_fix3_proof_equipment.sql", "20270506010100_design_library_seed_v4.sql", "20270507010100_design_library_seed_v5.sql", "20270508010100_design_library_seed_v6.sql", "20270509010100_design_library_seed_v7.sql"]) {
    const sql = (await Deno.readTextFile(new URL(f, dir))).replace(/^--.*$/gm, "").replace(/\$j\$[^]*?\$j\$/g, "");
    assert.ok(!/\b(delete|drop|truncate)\b/i.test(sql), `${f} is non-destructive`);
  }
  for (const d of DESIGNS) assert.ok(seed.includes(`'${d.key}'`), d.key);
  for (const old of ["hero_gradient", "services_cards", "features_icons"]) assert.ok(seed.includes(`('${old}', `), `${old} retired`);
});
