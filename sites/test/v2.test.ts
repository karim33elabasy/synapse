// Builder v2 (spec 025): schema, upgrade, renderer, CSS, escaping, embeds, custom code, credit, palette.
// Run: `npm test` (deno test --allow-read test/).

import assert from "node:assert/strict";
import {
  CODE_MAX_BYTES, CODE_SANDBOX, codeCsp, codeDoc, consentGaps, CSP, LIBRARY_ALL, LIMITS, NODES, newNode, paletteOf, paletteReport,
  previewPage, previewSections, render, richHtml, TEMPLATES, TEMPLATES_V1, upgradeDraft, upgradePages, validateSite,
} from "../src/index.ts";
import type { Node, OutputFile, Page, PageDraftV2 } from "../src/index.ts";
import { DATA, PAGE_CODES } from "./fixtures/elmagd.ts";
import { BEGIN_LANGUAGES, BEGIN_SITE, REAL_DATA } from "./fixtures/elmagd_real.ts";
import { LIVE_PAGES } from "./fixtures/elmagd_live.ts";

const file = (files: OutputFile[], path: string) => {
  const f = files.find((x) => x.path === path);
  assert.ok(f, `missing ${path}`);
  return f.body;
};
const SITE = { subdomain: "elmagd", default_lang: "ar", extra_langs: ["en"], settings: { show_prices: true } };
const pageOf = (sections: Node[], extra: Partial<PageDraftV2> = {}): Page[] =>
  [{ slug: "", kind: "home", title: { ar: "الرئيسية" }, draft: { schema: 2, sections, ...extra } }] as Page[];
let seq = 0;
const id = () => "t" + (seq++).toString(36);
/** A section holding the given items in one column. */
function one(...items: Node[]): Node {
  const s = newNode("section", id);
  s.children![0].children![0].children = items;
  return s;
}
const item = (type: string, props: Record<string, unknown> = {}, style?: Node["style"]): Node => ({ id: id(), type, props, ...(style ? { style } : {}) });
const codes = (r: { errors: { code: string }[] }) => r.errors.map((e) => e.code);

// ------------------------------------------------------------------------------------------------ catalogue
Deno.test("catalogue: every element and widget has a group, a tile icon, ar + en labels and a valid default node", () => {
  for (const d of Object.values(NODES)) {
    assert.ok(d.group, d.type);
    assert.ok(d.icon && d.label.ar && d.label.en, d.type);
  }
  const tiles = [...paletteOf("build"), ...paletteOf("clinic")].flatMap((g) => g.tiles.map((t) => t.type));
  for (const must of ["heading", "text", "image", "button", "gallery", "slideshow", "logo", "map", "video", "section", "row", "divider", "spacer", "code", "booking", "doctors"]) {
    assert.ok(tiles.includes(must), must);
  }
  // Every tile's default node, dropped into a column, is a valid page (except custom code with no consent, tested below).
  for (const t of tiles) {
    const n = newNode(t, id);
    const sections = t === "section" ? [n] : t === "row" ? [{ ...newNode("section", id), children: [n] }] : [one(n)];
    const r = validateSite(SITE, pageOf(sections));
    assert.deepEqual(r.errors.filter((e) => e.code !== "alt_missing"), [], t);
  }
});

// ------------------------------------------------------------------------------------------------ schema
Deno.test("schema v2: tree rules (no section in section, row in row, column in column; a section has rows)", () => {
  const ok = one(item("heading", { text: { ar: "أ" } }));
  assert.ok(validateSite(SITE, pageOf([ok])).ok);
  const empty: Node = { id: id(), type: "section", children: [] };
  assert.ok(codes(validateSite(SITE, pageOf([empty]))).includes("empty_section"));
  const nested = one(newNode("section", id));
  assert.ok(codes(validateSite(SITE, pageOf([nested]))).includes("bad_nesting"));
  const rowInRow: Node = { id: id(), type: "section", children: [{ id: id(), type: "row", props: { layout: "1" }, children: [newNode("row", id)] }] };
  assert.ok(codes(validateSite(SITE, pageOf([rowInRow]))).includes("bad_nesting"));
  const colInCol = one(newNode("column", id));
  assert.ok(codes(validateSite(SITE, pageOf([colInCol]))).includes("bad_nesting"));
  const badLayout = newNode("section", id, "1-1");
  badLayout.children![0].children!.pop();
  assert.ok(codes(validateSite(SITE, pageOf([badLayout]))).includes("bad_layout"));
  const kids = one(item("text", { text: { ar: "x" } }));
  (kids.children![0].children![0].children![0] as Node).children = [];
  assert.ok(codes(validateSite(SITE, pageOf([kids]))).includes("unknown_field"), "an element has no children");
});

Deno.test("schema v2: unknown fields, types, ids and duplicates are refused", () => {
  const s = one(item("heading", { text: { ar: "أ" }, onclick: "x" }));
  assert.ok(codes(validateSite(SITE, pageOf([s]))).includes("unknown_field"));
  assert.ok(codes(validateSite(SITE, pageOf([one(item("script", {}))]))).includes("unknown_type"));
  assert.ok(codes(validateSite(SITE, pageOf([one({ id: "BAD ID", type: "spacer" })]))).includes("bad_id"));
  const a = one(item("spacer"));
  const b = one({ ...a.children![0].children![0].children![0] });
  assert.ok(codes(validateSite(SITE, pageOf([a, b]))).includes("duplicate_id"));
  const x = structuredClone(pageOf([one(item("spacer"))]));
  (x[0].draft as unknown as Record<string, unknown>).extra = 1;
  assert.ok(codes(validateSite(SITE, x)).includes("unknown_field"));
  // header / footer only on the home page
  const p2 = [...pageOf([one(item("spacer"))]), { slug: "x", kind: "page", title: {}, draft: { schema: 2, sections: [], header: one(item("spacer")) } }] as Page[];
  assert.ok(codes(validateSite(SITE, p2)).includes("not_allowed"));
});

Deno.test("schema v2: limits (sections, rows, items per column, nodes per page, text lengths, draft size)", () => {
  const many = Array.from({ length: LIMITS.sections + 1 }, () => one(item("spacer")));
  assert.ok(codes(validateSite(SITE, pageOf(many))).includes("too_many"));
  const rows = newNode("section", id);
  rows.children = Array.from({ length: LIMITS.rowsPerSection + 1 }, () => newNode("row", id));
  assert.ok(codes(validateSite(SITE, pageOf([rows]))).includes("too_many"));
  const col = one(...Array.from({ length: LIMITS.itemsPerColumn + 1 }, () => item("spacer")));
  assert.ok(codes(validateSite(SITE, pageOf([col]))).includes("too_many"));
  const big = Array.from({ length: 40 }, () => one(...Array.from({ length: 20 }, () => item("spacer"))));
  assert.ok(codes(validateSite(SITE, pageOf(big))).includes("too_many_nodes"));
  assert.ok(codes(validateSite(SITE, pageOf([one(item("heading", { text: { ar: "ب".repeat(161) } }))]))).includes("too_long"));
  assert.ok(codes(validateSite(SITE, pageOf([one(item("text", { text: { ar: "ب".repeat(12001) } }))]))).includes("too_long"));
  assert.ok(codes(validateSite(SITE, pageOf([one(item("heading", { text: { ar: "a‮b" } }))]))).includes("bad_character"));
});

Deno.test("schema v2: style values are typed and ranged; nothing free-form", () => {
  const bad: Record<string, unknown>[] = [
    { desktop: { pt: 13 } }, { desktop: { pt: -1 } }, { desktop: { pt: 1.5 } }, { desktop: { maxw: 99999 } }, { desktop: { fs: "huge" } },
    { desktop: { color: "red" } }, { desktop: { color: "#fff;}body{display:none" } }, { desktop: { color: "url(x)" } },
    { desktop: { bg: { img: "https://evil.example/x.jpg" } } }, { desktop: { bg: { img: "/media/x.svg" } } },
    { desktop: { bg: { grad: { from: "primary", to: "accent", angle: 400 } } } }, { desktop: { bg: { ov: 95, overlay: "black" } } },
    { desktop: { position: "fixed" } }, { desktop: { css: "x" } }, { tablet: { w: 101 } }, { phone: { r: "huge" } },
    { anim: "spin" }, { delay: 5000 }, { cls: ["hidden"] }, { cls: ["lift", "lift"] }, { sticky: true }, { mobile: {} },
  ];
  for (const st of bad) {
    const r = validateSite(SITE, pageOf([one(item("spacer", {}, st as Node["style"]))]));
    assert.equal(r.ok, false, JSON.stringify(st));
  }
  const good = { desktop: { pt: 6, color: "#0f766e", bg: { color: "soft", img: "/media/0123456789abcdef0123456789abcdef.webp", fx: 30, fy: 70, overlay: "black", ov: 40 }, r: "lg", sh: "md" }, phone: { hide: true }, anim: "fade-up", delay: 200, cls: ["lift"] };
  assert.deepEqual(validateSite(SITE, pageOf([one(item("spacer", {}, good as Node["style"]))])).errors, []);
  const sticky = one(item("spacer"));
  sticky.style = { sticky: true };
  assert.ok(validateSite(SITE, pageOf([sticky])).ok, "sticky is for sections");
});

Deno.test("schema v2: links, images (alt required), embeds and anchors", () => {
  const btn = (link: string) => one(item("button", { label: { ar: "x" }, link }));
  for (const l of ["https://ok.example/x", "tel:+20100", "mailto:a@b.co", "/", "/privacy", "/privacy#faq", "#faq", "@book", "@call", "@whatsapp", "@map"]) {
    assert.ok(validateSite(SITE, pageOf([btn(l)])).ok, l);
  }
  for (const l of ["javascript:alert(1)", "http://x.example", "data:text/html,x", "//evil.example", "@pay", "/../x", "#A B", "https://a@b.example/"]) {
    assert.ok(codes(validateSite(SITE, pageOf([btn(l)]))).includes("bad_link"), l);
  }
  const rich = one(item("text", { text: { ar: "[انقر](javascript:alert(1))" } }));
  assert.ok(codes(validateSite(SITE, pageOf([rich]))).includes("bad_link"));
  const img = "/media/0123456789abcdef0123456789abcdef.webp";
  // Spec 030: a picture without a description saves (the editor warns); it used to block the whole page.
  assert.ok(!codes(validateSite(SITE, pageOf([one(item("image", { src: img }))]))).includes("alt_missing"));
  assert.ok(validateSite(SITE, pageOf([one(item("image", { src: img, decorative: true }))])).ok);
  assert.ok(validateSite(SITE, pageOf([one(item("image", { src: img, alt: { ar: "الاستقبال" } }))])).ok);
  assert.ok(!validateSite(SITE, pageOf([one(item("video", { provider: "youtube", vid: "abc" }))])).ok);
  assert.ok(validateSite(SITE, pageOf([one(item("video", { provider: "youtube", vid: "dQw4w9WgXcQ" }))])).ok);
  assert.ok(!validateSite(SITE, pageOf([one(item("video", { provider: "vimeo", vid: "dQw4w9WgXcQ" }))])).ok);
  const a = one(item("spacer")), b = one(item("spacer"));
  a.props = { anchor: "faq" };
  b.props = { anchor: "faq" };
  assert.ok(codes(validateSite(SITE, pageOf([a, b]))).includes("duplicate_anchor"));
});

// ------------------------------------------------------------------------------------------------ escaping
const XSS = [`<script>alert(1)</script>`, `"><img src=x onerror=alert(1)>`, `' onmouseover='alert(1)`, "javascript:alert(1)", "`${1}`</style><script>x</script>"];

Deno.test("escaping: hostile text in every v2 element and widget comes out as text", () => {
  for (const x of XSS) {
    const t = { ar: x, en: x };
    const t30 = { ar: x.slice(0, 30), en: x.slice(0, 30) };
    const items: Node[] = [
      item("heading", { text: t, level: "h2" }), item("text", { text: { ar: `**${x}** [${x}](https://ok.example) {accent:${x}}\n- ${x}` } }),
      item("button", { label: t, link: "@call" }), item("buttons", { items: [{ label: t, link: "https://ok.example/?q=1" }] }),
      item("video", { provider: "youtube", vid: "dQw4w9WgXcQ", title: t }), item("icon", { name: "star", label: t }),
      item("list", { items: [{ text: t }] }), item("quote", { text: t, cite: t }), item("counter", { value: 5, prefix: { ar: "<" }, suffix: { ar: "\">" }, label: t }),
      item("countdown", { until: "2030-01-01T10:00", label: t, ended: t }), item("map", { query: t }),
      item("accordion", { items: [{ title: t, body: t }] }), item("tabs", { items: [{ label: t, body: t }] }),
      item("card", { title: t, text: t, link: "/privacy", cta: t30, icon: "heart" }), item("badge", { text: t }),
      item("menu", { items: [{ label: t, link: "#faq" }] }), item("specialties", { title: t, intro: t }), item("branches", { title: t }),
      item("stats", { items: [{ kind: "custom", value: 3, label: t, suffix: { ar: "<b>" } }] }), item("call", { label: t30 }),
      item("insurance", { title: t, items: [{ name: t }] }), item("qr", { code: "abc123", label: t }), item("offer", { title: t, body: t, note: t }),
      item("whatsapp", { title: t, label: t30, text: t }), item("faq", { title: t, items: [{ question: t, answer: t }] }),
      item("header", { menu: "custom", items: [{ label: t, link: "/" }], cta: t30 }), item("footer", { text: t, links: [{ label: t, link: "/" }] }),
      item("code", { title: t, html: x, css: x, js: x }),
    ];
    const pages = pageOf([one(...items.slice(0, 15)), one(...items.slice(15))], { page: { seo_title: t, seo_desc: t } });
    const data = structuredClone(DATA);
    data.clinic.name = t;
    data.branches[0].address = t;
    const r = validateSite(SITE, pages);
    assert.deepEqual(r.errors, [], x);
    const files = render(SITE, pages, data, { pageCodes: PAGE_CODES });
    for (const f of files.filter((y) => y.path.endsWith(".html") && !y.path.startsWith("_code/"))) {
      const b = f.body;
      assert.ok(!b.includes("<script>alert") && !b.includes("<script>x"), `${f.path} raw script`);
      assert.ok(!/<img[^>]*onerror/i.test(b.replace(/"[^"]*"/g, '""')), "attribute injection");
      assert.ok(!/<[a-z][^>]*\son\w+\s*=/i.test(b.replace(/"[^"]*"/g, '""')), "event handler");
      assert.ok(!/(href|src)="\s*javascript:/i.test(b), "javascript url");
      for (const sc of b.match(/<script\b[^>]*>/g) ?? []) assert.match(sc, /^<script (src="(\.\.\/)*assets\/(form|booking|ui)\.js" defer|type="application\/ld\+json")>$/);
      assert.ok(!/<style\b/.test(b) && !/\sstyle="/.test(b), "no inline style");
    }
  }
});

Deno.test("rich text: only the fixed tags, links checked, markup escapes", () => {
  const link = (l: string) => (l.startsWith("https://") ? { href: l, ext: true } : null);
  assert.equal(richHtml("**a** *b* __c__ [d](https://x.example) {accent:e}", link),
    '<p><strong>a</strong> <em>b</em> <u>c</u> <a href="https://x.example" rel="noopener" target="_blank">d</a> <span class="tc-accent">e</span></p>');
  assert.equal(richHtml("- one\n- two\n\n1. a\n2. b", link), "<ul><li>one</li><li>two</li></ul><ol><li>a</li><li>b</li></ol>");
  assert.equal(richHtml("[x](javascript:alert(1))", link), "<p>x</p>");
  assert.equal(richHtml("<b>\\*not bold\\*</b>", link), "<p>&lt;b&gt;*not bold*&lt;/b&gt;</p>");
});

// ------------------------------------------------------------------------------------------------ upgrade
function texts(v: unknown, out: string[] = []): string[] {
  if (typeof v === "string") out.push(v);
  else if (Array.isArray(v)) v.forEach((x) => texts(x, out));
  else if (v && typeof v === "object") for (const [k, x] of Object.entries(v)) if (k === "ar" || k === "en" || typeof x === "object") texts(x, out);
  return out;
}

Deno.test("v1 → v2 upgrade: the three v1 templates and the live Elmagd drafts keep their meaning", () => {
  const cases: [string, Page[], string][] = [
    ...Object.entries(TEMPLATES_V1).map(([k, t]) => [k, t.pages, t.theme.style ?? "classic"] as [string, Page[], string]),
    ["elmagd-live", LIVE_PAGES, "classic"],
  ];
  for (const [key, v1pages, style] of cases) {
    const up = upgradePages(structuredClone(v1pages), style);
    // Valid, deterministic, and idempotent.
    assert.deepEqual(validateSite(SITE, up).errors, [], key);
    assert.deepEqual(upgradePages(structuredClone(v1pages), style), up, `${key}: deterministic`);
    assert.deepEqual(upgradePages(up, style), up, `${key}: idempotent`);
    for (const [i, p] of v1pages.entries()) {
      const d1 = p.draft as { sections: { id: string; type: string; content: Record<string, unknown> }[] };
      const d2 = up[i].draft as PageDraftV2;
      // Every owner text survives (rich text escapes markup characters only).
      const after = JSON.stringify(d2).replace(/\\\\/g, "");
      for (const s of d1.sections.filter((x) => !(x.type === "footer" && p.slug !== ""))) for (const t of texts(s.content)) assert.ok(after.includes(JSON.stringify(t).slice(1, -1).replace(/\\\\/g, "")), `${key}: text kept: ${t.slice(0, 40)}`);
      // Every v1 section is a v2 section with its id (footers move to the site footer on home).
      const ids = new Set(d2.sections.map((s) => s.id));
      for (const s of d1.sections) {
        if (s.type === "footer") continue;
        assert.ok(ids.has(s.id), `${key}: section ${s.id}`);
      }
      // Widgets keep the v1 content as props.
      for (const s of d1.sections.filter((x) => !["hero", "text", "footer"].includes(x.type))) {
        const sec = d2.sections.find((x) => x.id === s.id)!;
        const w = sec.children![0].children![0].children![0];
        assert.equal(w.type, s.type);
        for (const [k, v] of Object.entries(s.content)) assert.deepEqual(w.props![k], v, `${key}: ${s.id}.${k}`);
      }
    }
    // The home page carries the site header; its v1 footer became the site footer.
    const home = up.find((p) => p.slug === "")!.draft as PageDraftV2;
    assert.equal(home.header?.children?.[0].children?.[0].children?.[0].type, "header");
    assert.equal(home.footer?.children?.[0].children?.[0].children?.[0].type, "footer");
  }
});

Deno.test("v1 → v2 render: same clinic data, anchors, menu, buttons and fallbacks as v1 had", () => {
  const files = render({ ...BEGIN_SITE, extra_langs: [] } as never, structuredClone(LIVE_PAGES), REAL_DATA, { languages: BEGIN_LANGUAGES });
  const ar = file(files, "index.html");
  // The two contact bands have neither phone nor address here: left out, as in v1.
  assert.ok(!ar.includes('id="contact"') && !ar.includes('id="s-s8"'));
  // No address or hours in this snapshot: the hours band is left out too.
  for (const anchor of ["offer", "hero", "s-s4cjd91hqh", "text", "services", "doctors", "faq", "form"]) {
    assert.ok(ar.includes(`id="${anchor}"`), anchor);
  }
  assert.ok(ar.includes('href="#services"') && ar.includes('href="#form"'), "menu links as v1");
  assert.ok(ar.includes("تاج زيركون") && ar.includes("ياسمين عبدالعزيز"), "clinic data");
  // No phone, no WhatsApp: the hero's "form" button stays, its call / WhatsApp partner is left out.
  assert.ok(!ar.includes("tel:") && !ar.includes("wa.me"));
  assert.ok(ar.includes('href="#form"><svg'), "book button leads to the form");
  assert.ok(ar.includes('<form class="rq" data-syn-form'));
  assert.ok(ar.includes("يعمل بـ SYNAPSE · BondX Tech"), "platform credit");
});

// ------------------------------------------------------------------------------------------------ renderer
Deno.test("renderer v2: templates valid, deterministic, within the 200 KB budget; RTL and LTR", () => {
  for (const [key, t] of Object.entries(TEMPLATES)) {
    const site = { ...SITE, theme: t.theme };
    assert.deepEqual(validateSite(site, t.pages).errors, [], key);
    const a = render(site, structuredClone(t.pages), DATA, { pageCodes: PAGE_CODES });
    const b = render(site, structuredClone(t.pages), DATA, { pageCodes: PAGE_CODES });
    assert.deepEqual(a, b, `${key}: same bytes`);
    const assets = (p: string) => a.filter((f) => f.path.startsWith("assets/") && (f.path.endsWith(".js") || f.path === "assets/site.css" || f.path === p));
    for (const f of a.filter((x) => x.path.endsWith("index.html"))) {
      const slug = f.path.replace(/^(en\/)?/, "").replace(/index\.html$/, "").replace(/\/$/, "");
      const total = f.body.length + assets(`assets/pg${slug ? "-" + slug : ""}.css`).reduce((n, x) => n + x.body.length, 0);
      assert.ok(total < 200 * 1024, `${key} ${f.path}: ${total} bytes`);
    }
    assert.match(file(a, "index.html"), /<html lang="ar" dir="rtl">/);
    assert.match(file(a, "en/index.html"), /<html lang="en" dir="ltr">/);
    // Logical properties only in our layer (works both ways).
    assert.ok(!/(margin|padding)-(left|right):/.test(file(a, "assets/site.css") + file(a, "assets/pg.css")), `${key}: physical sides`);
  }
});

Deno.test("renderer v2: per-breakpoint styles compile to classes and media queries (desktop first)", () => {
  const s = one(item("heading", { text: { ar: "أ" } }, { desktop: { fs: "4xl", pt: 6, align: "center" }, tablet: { fs: "3xl" }, phone: { fs: "2xl", hide: true } }));
  const files = render(SITE, pageOf([s]), DATA);
  const css = file(files, "assets/pg.css");
  const h = s.children![0].children![0].children![0].id;
  assert.match(css, new RegExp(`^\\.i-${h}\\{[^}]*padding-top:32px[^}]*text-align:center[^}]*font-size:`));
  assert.match(css, new RegExp(`@media \\(max-width:1023\\.98px\\)\\{\\.i-${h}\\{font-size:`));
  assert.match(css, new RegExp(`@media \\(max-width:639\\.98px\\)\\{\\.i-${h}\\{display:none!important;font-size:`));
  assert.ok(file(files, "index.html").includes(`class="e e-heading lv-h2 i-${h}"`));
  assert.ok(file(files, "index.html").includes('<link rel="stylesheet" href="assets/pg.css">'));
  // Rows stack on phone, 3+ columns go two per line on tablet (site.css).
  const site = file(files, "assets/site.css");
  assert.ok(site.includes("@media (max-width:639.98px){.rw{grid-template-columns:minmax(0,1fr)}}"));
});

Deno.test("renderer v2: backgrounds through /media, lazy images with sizes, first section eager", () => {
  const img = "/media/0123456789abcdef0123456789abcdef.webp";
  const s1 = one(item("image", { src: img, alt: { ar: "صورة" }, w: 800, h: 600 }));
  s1.style = { desktop: { bg: { img, fx: 20, fy: 80, overlay: "black", ov: 40 } } };
  const s2 = one(item("image", { src: img, alt: { ar: "صورة" }, w: 800, h: 600 }));
  const files = render(SITE, pageOf([s1, s2]), DATA);
  const html = file(files, "index.html");
  const css = file(files, "assets/pg.css");
  assert.ok(css.includes(`background-image:url("${img}")`) && css.includes("background-position:20% 80%"));
  assert.ok(css.includes("::before{content:\"\";position:absolute;inset:0;z-index:-1") && css.includes("opacity:0.4"));
  assert.ok(html.includes(`<img src="${img}" alt="صورة" width="800" height="600" fetchpriority="high"`));
  assert.ok(html.includes(`<img src="${img}" alt="صورة" width="800" height="600" loading="lazy"`));
});

Deno.test("embeds: click-to-load facade, sandbox in the script only, CSP frame-src per page", () => {
  const files = render(SITE, [
    ...pageOf([one(item("text", { text: { ar: "x" } }))]),
    { slug: "video", kind: "page", title: { ar: "فيديو" }, draft: { schema: 2, sections: [one(item("video", { provider: "youtube", vid: "dQw4w9WgXcQ", title: { ar: "جولة" } }), item("map", { query: { ar: "مدينة نصر" } }))] } },
  ] as Page[], DATA);
  const home = files.find((f) => f.path === "index.html")!;
  const vid = files.find((f) => f.path === "video/index.html")!;
  assert.equal(home.frames, undefined);
  assert.deepEqual(vid.frames, ["gmaps", "youtube"]);
  assert.ok(!/<iframe/.test(vid.body), "no frame before the click");
  assert.ok(vid.body.includes('data-emb="yt" data-id="dQw4w9WgXcQ"') && vid.body.includes('href="https://www.youtube.com/watch?v=dQw4w9WgXcQ"'));
  assert.match(vid.body, /frame-src https:\/\/challenges\.cloudflare\.com https:\/\/www\.google\.com https:\/\/www\.youtube-nocookie\.com;/);
  assert.match(home.body, /frame-src https:\/\/challenges\.cloudflare\.com;/);
  assert.ok(CSP.includes("font-src 'self'"));
  assert.ok(file(files, "assets/ui.js").includes("allow-scripts allow-same-origin allow-presentation"));
});

// ------------------------------------------------------------------------------------------------ custom code
Deno.test("custom code: never in the page; a sandboxed frame on the code origin; limits; switch; templates", () => {
  const secret = "<script>document.title='PWNED'</script>";
  const s = one(item("code", { title: { ar: "حاسبة" }, html: secret, css: "body{color:red}", js: "parent.document.body.remove()", height: "fixed", h_desktop: 300, h_phone: 500 }));
  const files = render(SITE, pageOf([s]), DATA, { codeBase: "https://elmagd--code.bondxtech.com/7/" });
  const html = file(files, "index.html");
  const nid = s.children![0].children![0].children![0].id;
  for (const f of files.filter((x) => !x.path.startsWith("_code/"))) assert.ok(!f.body.includes("PWNED") && !f.body.includes("parent.document"), f.path);
  assert.ok(html.includes(`<iframe class="code-f" src="https://elmagd--code.bondxtech.com/7/index-${nid}.html" title="حاسبة" sandbox="${CODE_SANDBOX}" loading="lazy" referrerpolicy="no-referrer" data-code="fixed">`));
  assert.ok(!CODE_SANDBOX.includes("allow-same-origin") && !CODE_SANDBOX.includes("allow-top-navigation"));
  assert.match(html, /frame-src https:\/\/challenges\.cloudflare\.com https:\/\/elmagd--code\.bondxtech\.com;/);
  assert.deepEqual(files.find((f) => f.path === "index.html")!.frames, ["code"]);
  const doc = file(files, `_code/index-${nid}.html`);
  assert.ok(doc.includes(secret) && doc.includes("parent.postMessage({syn:\"h\""));
  const css = file(files, "assets/pg.css");
  assert.ok(css.includes(`.i-${nid} iframe{height:300px}`) && css.includes(`@media (max-width:639.98px){.i-${nid} iframe{height:500px}`));
  assert.match(codeCsp("https://elmagd.bondxtech.com"), /^sandbox allow-scripts allow-forms allow-popups allow-popups-to-escape-sandbox; default-src 'none';.*frame-ancestors https:\/\/elmagd\.bondxtech\.com$/);
  // Limits.
  assert.ok(codes(validateSite(SITE, pageOf([one(item("code", { html: "x".repeat(CODE_MAX_BYTES + 1) }))]))).includes("too_large"));
  assert.ok(codes(validateSite(SITE, pageOf([one(...Array.from({ length: 6 }, () => item("code", { html: "x" })))]))).includes("too_many"));
  assert.ok(codes(validateSite(SITE, pageOf([one(item("code", { html: "a\u0000b" }))]))).includes("bad_character"));
  // Templates without the platform's consent may not hold it.
  assert.ok(codes(validateSite(SITE, pageOf([s]), undefined, { customCode: false })).includes("not_allowed"));
  // Platform kill switch: the element renders nothing and no code file is published.
  const off = render({ ...SITE, settings: { custom_code: "off" } } as never, pageOf([s]), DATA);
  assert.ok(!file(off, "index.html").includes("code-f") && !off.some((f) => f.path.startsWith("_code/")));
  assert.ok(codeDoc({ html: "<p>x</p>" }).startsWith("<!doctype html>"));
});

// ------------------------------------------------------------------------------------------------ credit, palette, consent, library
Deno.test("platform credit: outside the tree, on every page, only the platform switch hides it", () => {
  const t = TEMPLATES.clinical_home;
  for (const mode of [undefined, "light", "off"]) {
    const files = render({ ...SITE, theme: t.theme, settings: { credit_footer: mode } } as never, structuredClone(t.pages), DATA);
    for (const f of files.filter((x) => x.path.endsWith(".html") && !x.path.startsWith("_code/"))) {
      const has = f.body.includes('<div class="credit') && f.body.includes('href="https://bondxtech.com"');
      assert.equal(has, mode !== "off", `${mode} ${f.path}`);
      if (mode === "light") assert.ok(f.body.includes('class="credit light"'));
    }
  }
  // No style key can target it (generated selectors are `.i-<id>` only) and nothing can be positioned fixed.
  assert.ok(!Object.keys((NODES.section.props)).includes("css"));
});

Deno.test("palette: tokens, swatches, contrast report with fixes", () => {
  const theme = { palette: "teal", colors: { primary: "#ffe066", text: "#999999", bg: "#ffffff" }, swatches: [{ name: "gold", hex: "#c9a227" }] };
  assert.deepEqual(validateSite({ ...SITE, theme }, TEMPLATES.clinical_home.pages).errors, []);
  assert.ok(!validateSite({ ...SITE, theme: { colors: { primary: "red" } } }, TEMPLATES.clinical_home.pages).ok);
  assert.ok(!validateSite({ ...SITE, theme: { swatches: Array(7).fill({ name: "a", hex: "#000000" }) } }, TEMPLATES.clinical_home.pages).ok);
  const css = file(render({ ...SITE, theme } as never, structuredClone(TEMPLATES.clinical_home.pages), DATA), "assets/site.css");
  // Spec 026: the owner's colour is the brand, fitted into the theme's roles (a pale yellow becomes a readable one).
  assert.ok(css.includes("--sw-gold:#c9a227") && css.includes("--p:var(--brand)") && /--brand:#[0-9a-f]{6}/.test(css));
  assert.ok(!css.includes("--brand:#ffe066"), "never used raw when it cannot carry white text");
  const rep = paletteReport(theme.colors);
  const text = rep.find((x) => x.pair === "text/bg")!;
  assert.equal(text.ok, false);
  assert.ok(text.fix && /^#[0-9a-f]{6}$/.test(text.fix));
  assert.ok(validateSite(SITE, pageOf([one(item("spacer", {}, { desktop: { bg: { color: "sw-gold" } } }))])).ok);
});

Deno.test("consent: v2 widgets anywhere in the tree are checked like v1 sections", () => {
  const w = item("testimonials", { items: [{ text: { ar: "ممتاز" }, name: "م. أ", consented: true }, { text: { ar: "لا" }, name: "س", consented: false }] });
  const gaps = consentGaps(pageOf([one(w)]), []);
  assert.deepEqual(gaps.map((g) => `${g.section}#${g.item}:${g.code}`), [`${w.id}#2:consent_missing`]);
});

Deno.test("library: every design is valid and renders; editor previews match the page", () => {
  assert.ok(LIBRARY_ALL.length >= 15);
  for (const e of LIBRARY_ALL) {
    const pages = pageOf([structuredClone(e.section)]);
    assert.deepEqual(validateSite(SITE, pages).errors, [], e.key);
    const files = render(SITE, pages, DATA, { pageCodes: PAGE_CODES });
    const pv = previewSections(SITE, pages, DATA, "", "ar", { pageCodes: PAGE_CODES, examples: "hide" });
    const html = file(files, "index.html").replace(/ data-config="[^"]*"/g, "");
    for (const s of pv.sections) if (s.html) assert.ok(html.includes(s.html.replace(/ data-config="[^"]*"/g, "")), `${e.key}: preview = page`);
  }
  const pp = previewPage(SITE, TEMPLATES.atelier_home.pages, DATA, "", "en");
  assert.ok(pp.html.includes('lang="en" dir="ltr"') && pp.html.includes("noindex"));
});

Deno.test("AI never gets custom code; upgrade of a single draft keeps v2 drafts as they are", () => {
  assert.equal(NODES.code.ai, false);
  const v2 = TEMPLATES.clinical_home.pages[0].draft as PageDraftV2;
  assert.equal(upgradeDraft(v2 as never, { home: true }), v2);
});

Deno.test("SQL mirrors the catalogue: the latest seed migration holds build_sql.ts's node types and layouts", async () => {
  // Spec 026: the design-language seed carries the current catalogue (test/design.test.ts checks the whole body).
  const { catalogSql } = await import("../build_sql.ts");
  // The latest migration that (re)defines the node types carries the current catalogue.
  const dir = new URL("../../supabase/migrations/", import.meta.url);
  const names = [...Deno.readDirSync(dir)].map((e) => e.name).filter((x) => x.endsWith(".sql")).sort().reverse();
  let mig = "";
  for (const f of names) {
    const body = Deno.readTextFileSync(new URL(f, dir));
    if (body.includes("function public._site_node_types()")) { mig = body; break; }
  }
  assert.ok(mig.includes(catalogSql()), "the catalogue changed: ship build_sql.ts catalogSql() in a new migration");
  for (const t of Object.keys(NODES)) assert.ok(mig.includes(`'${t}'`), t);
});

// ------------------------------------------------------------------------------------------------ AI (v2 trees)
import { aiSystemV2, cleanAiPageV2, cleanAiSectionV2 } from "../src/ai2.ts";

Deno.test("AI v2: a model's section becomes a valid tree; HTML, URLs, scripts, code, foreign images and bad styles are dropped", () => {
  const img = "/media/0123456789abcdef0123456789abcdef.webp";
  const raw = { section: {
    type: "section", props: { anchor: "hero", tone: "dark" },
    style: { desktop: { pt: 11, pb: 11, bg: { img, overlay: "black", ov: 45, position: "fixed" }, css: "x" }, anim: "fade-up" },
    children: [{ type: "row", props: { layout: "1-1-1" }, children: [
      { type: "column", children: [
        { type: "heading", props: { text: { ar: "<script>alert(1)</script>ابتسامة 100% مضمونة. أجمل ابتسامة", en: "Best smile" }, level: "h1" } },
        { type: "text", props: { text: { ar: "[اضغط](https://evil.example) أو [احجز](@book) **الآن**", en: "x" } } },
        { type: "button", props: { label: { ar: "احجز" }, link: "javascript:alert(1)" } },
        { type: "code", props: { html: "<script>steal()</script>" } },
        { type: "image", props: { src: "/media/ffffffffffffffffffffffffffffffff.webp", alt: { ar: "x" } } },
        { type: "badge", text: { ar: "جديد" }, tone: "soft" },
      ] },
      { type: "column", style: { desktop: { color: "url(javascript:1)", pt: 99, r: "lg" } }, children: [{ type: "stats", props: { items: [{ kind: "doctors" }] } }] },
    ] }],
  } };
  const r = cleanAiSectionV2(raw, ["ar", "en"], img);
  assert.equal(r.ok, true);
  const s = (r as { value: Node }).value;
  const json = JSON.stringify(s);
  assert.ok(!json.includes("<script") && !json.includes("evil.example") && !json.includes("javascript") && !json.includes("steal"));
  assert.ok(!json.includes("مضمونة"), "the medical promise sentence is removed");
  assert.ok(!json.includes("ffffffff"), "only the owner's picture");
  assert.ok(json.includes(img) && json.includes("[احجز](@book)"));
  assert.ok(!json.includes('"code"') && !json.includes('"css"') && !json.includes('"position"'));
  assert.equal(s.children![0].props!.layout, "1-1", "layout follows the columns kept");
  assert.deepEqual(validateSite(SITE, pageOf([s])).errors, []);
  assert.ok(r.notes.some((n) => n.code === "unknown_type") && r.notes.some((n) => n.code === "link_removed"));
});

Deno.test("AI v2: a page answer is cleaned to a valid draft; nothing usable → try_again; the prompt fixes the task", () => {
  const ok = cleanAiPageV2({ title: { ar: "عرض" }, sections: [
    { type: "section", children: [{ type: "row", props: { layout: "1" }, children: [{ type: "column", children: [{ type: "heading", props: { text: { ar: "عرض" } } }] }] }] },
    { type: "section", children: [] }, { type: "script" },
  ] }, ["ar"], "landing");
  assert.equal(ok.ok, true);
  assert.equal((ok as { value: { draft: PageDraftV2 } }).value.draft.sections.length, 1);
  assert.equal(cleanAiPageV2({ sections: [{ type: "row" }] }, ["ar"], "landing").ok, false);
  assert.equal(cleanAiSectionV2("<html>", ["ar"]).ok, false);
  const sys = aiSystemV2("draft_section");
  assert.ok(sys.includes("Egyptian Arabic") && sys.includes("Never write HTML") && !/\bcode\b \(/.test(sys));
});

Deno.test("AI v2: the live model answer (2026-12-02, synthetic clinic) passes the check and renders as a valid section", async () => {
  const fx = JSON.parse(await Deno.readTextFile(new URL("./fixtures/ai_live_section.json", import.meta.url)));
  const r = cleanAiSectionV2(fx.answer, ["ar", "en"], null);
  assert.equal(r.ok, true, JSON.stringify(r.notes));
  const s = (r as { value: Node }).value;
  assert.ok(JSON.stringify(s).includes("{accent:") === false, "colour spans only in rich text");
  assert.ok(JSON.stringify(s).includes("تبييض الأسنان المتقدم"), "the words of a colour span in a heading stay");
  const files = render(SITE, pageOf([s]), DATA);
  assert.ok(file(files, "index.html").includes("ابتسم بثقة"));
});
