// Fix round (design-director critique, 2026-12-03): the publish-time honesty layer on every whole-site template and
// landing, the monogram, the header's clinic name, service names in tabs, the overlay header offset and the empty states.
import assert from "node:assert/strict";
import { PAGE_TEMPLATES, render, THEME_TEMPLATES, validateSite } from "../src/index.ts";
import { previewPage } from "../src/render.ts";
import { monogram } from "../src/monogram.ts";
import { CSS3 } from "../src/css3.ts";
import type { Node } from "../src/index.ts";
import type { SiteData } from "../src/types.ts";
import { DATA_THIN_DERMA } from "./fixtures/verticals.ts";
import { DATA_GAPS } from "./fixtures/gaps.ts";

const site = (pack: string, settings: Record<string, unknown> = {}) =>
  ({ subdomain: "hala", default_lang: "ar", extra_langs: [], theme: { pack }, settings: { show_prices: true, ...settings } });
type P = { slug: string; kind: string; title: unknown; draft: { schema: 2; sections: Node[] } };

/** Every string an `example` node / item or a `hint` node carries (Arabic, at least 8 characters). */
function sampleTexts(nodes: unknown): { ex: string[]; hint: string[]; plain: string[] } {
  const ex: string[] = [], hint: string[] = [], plain: string[] = [];
  const strings = (v: unknown, out: string[]) => {
    if (typeof v === "string") return;
    if (Array.isArray(v)) return v.forEach((x) => strings(x, out));
    if (v && typeof v === "object") {
      const o = v as Record<string, unknown>;
      if (typeof o.ar === "string" && o.ar.trim().length >= 8) out.push(o.ar.replace(/\{[a-z]+:([^}]*)\}/g, "$1").replace(/\s*\|\s*/g, " ").replace(/\s+/g, " ").trim());
      for (const [k, x] of Object.entries(o)) if (k !== "ar" && k !== "by_vertical" && k !== "v") strings(x, out);
    }
  };
  const walk = (v: unknown) => {
    if (Array.isArray(v)) return v.forEach(walk);
    if (!v || typeof v !== "object") return;
    const o = v as Record<string, unknown>;
    const props = (o.props ?? {}) as Record<string, unknown>;
    if (o.type && props.example === true) strings(props, ex);
    else if (o.type && props.hint === true) strings(props, hint);
    else {
      for (const x of Object.values(props)) {
        if (Array.isArray(x)) for (const it of x) {
          // An unconsented quote placeholder never renders (not even in the preview); the consent rule covers it.
          const io = (it && typeof it === "object" ? it : {}) as Record<string, unknown>;
          if (io.example === true && io.consented === false) continue;
          strings(it, io.example === true ? ex : plain);
        }
        else strings(x, plain);
      }
      if (Array.isArray(o.children)) o.children.forEach(walk);
      if (Array.isArray(o.sections)) o.sections.forEach(walk);
    }
  };
  walk(nodes);
  // A sample that repeats the page's own words (an offer titled like the H1) is not a leak.
  return { ex: ex.filter((e) => !plain.some((t) => t.includes(e))), hint, plain };
}

/** The published pages and the editor preview of every whole-site template and landing, with one clinic's data. */
function* cases(data: SiteData) {
  for (const t of THEME_TEMPLATES) yield { key: t.key, pack: String(t.theme.pack), pages: structuredClone(t.pages) as unknown as P[], data };
  for (const l of PAGE_TEMPLATES) {
    const home = THEME_TEMPLATES.find((t) => t.theme.pack === l.theme)!;
    yield { key: l.key, pack: l.theme, data, pages: structuredClone([home.pages[0], ...home.pages.filter((p) => p.slug === "privacy"), { slug: l.slug, kind: l.kind, title: l.title, draft: l.draft }]) as unknown as P[] };
  }
}
const textOf = (html: string) => html.replace(/<script[\s\S]*?<\/script>/g, "").replace(/<style[\s\S]*?<\/style>/g, "").replace(/<[^>]+>/g, " ").replace(/&[a-z]+;|&#\d+;/g, " ").replace(/\s+/g, " ");

for (const [label, data] of [["thin derma", DATA_THIN_DERMA], ["full dental", DATA_GAPS]] as const) {
  Deno.test(`honesty layer (${label}): published pages carry no example values, authoring hints, badges or empty frames`, () => {
    const problems: string[] = [];
    for (const k of cases(data)) {
      const v = validateSite(site(k.pack), k.pages as never);
      assert.ok(v.ok, k.key + JSON.stringify(!v.ok && v.errors.slice(0, 3)));
      const files = render(site(k.pack), structuredClone(k.pages) as never, data);
      for (const pg of k.pages) {
        const path = pg.slug ? `${pg.slug}/index.html` : "index.html";
        const body = files.find((f) => f.path === path)?.body;
        if (!body) continue;
        const { ex, hint } = sampleTexts(pg.draft);
        const text = textOf(body.slice(body.indexOf("<main"), body.indexOf("</main>")));
        for (const m of [/data-ex=/, /data-req=/, /data-hint=/, /class="[^"]*\bis-(?:ex|hint|req)\b/, /class="ed-note"/]) if (m.test(body)) problems.push(`${k.key}/${pg.slug}: ${m}`);
        for (const s of ex) if (text.includes(s) && !s.includes("السعر يبدأ من")) problems.push(`${k.key}/${pg.slug}: example «${s.slice(0, 40)}»`);
        for (const s of hint) if (text.includes(s)) problems.push(`${k.key}/${pg.slug}: hint «${s.slice(0, 40)}»`);
        // Claims the clinic's data has not backed: «limited offer», instalments / valU / InstaPay (no proof in fixtures).
        // (An H1 is never hidden by core; the library rewrites claim H1s, CORE-NOTES § 6.)
        const noH1 = textOf(body.slice(body.indexOf("<main"), body.indexOf("</main>")).replace(/<h1[\s\S]*?<\/h1>/g, ""));
        for (const m of [/لفترة محدودة/, /valU/, /InstaPay/, /تقسيط/]) if (m.test(noH1)) problems.push(`${k.key}/${pg.slug}: claim ${m}`);
        // No empty frames: a section always says more than a heading.
        for (const sec of body.match(/<section\b[\s\S]*?<\/section>/g) ?? []) {
          if (/<(img|svg|iframe|form|video|ul|ol|dl|table|figure|details|a)\b/.test(sec.replace(/^<section[^>]*>/, ""))) continue;
          const t = textOf(sec).trim();
          if (t.length < 50) problems.push(`${k.key}/${pg.slug}: thin section «${t.slice(0, 60)}»`);
        }
        // No letter plate stands in for a doctor's portrait (the text card does; its small head monogram is not one).
        if (/class="[^"]*dr-(?:card|spot)[^"]*"[\s\S]{0,400}class="plate(?! pl-mono sm")/.test(body) && !data.doctors.some((d) => (d as { photo_url?: string }).photo_url)) problems.push(`${k.key}/${pg.slug}: doctor plate`);
      }
    }
    assert.deepEqual(problems.slice(0, 30), [], `${problems.length} problems`);
  });
}

Deno.test("honesty layer: the editor preview shows the same examples badged «مثال»", () => {
  const missing: string[] = [];
  let badged = 0;
  for (const k of cases(DATA_THIN_DERMA)) {
    for (const pg of k.pages) {
      const { ex } = sampleTexts(pg.draft);
      if (!ex.length) continue;
      const { html } = previewPage(site(k.pack), structuredClone(k.pages) as never, DATA_THIN_DERMA, pg.slug, "ar");
      if (/data-ex="مثال"/.test(html)) badged++;
      else missing.push(`${k.key}/${pg.slug}`);
    }
  }
  assert.deepEqual(missing, []);
  assert.ok(badged > 20, String(badged));
});

Deno.test("monogram: skips «ال», «مركز», «عيادة/عيادات», «د.»; «ه» never reads as «٥»", () => {
  assert.equal(monogram("عيادة هالة للجلدية"), "هـ");
  assert.equal(monogram("مركز المجد لطب الأسنان"), "م");
  assert.equal(monogram("عيادات لمسة للجلدية والليزر"), "ل");
  assert.equal(monogram("د. نهى الشريف"), "ن");
  assert.equal(monogram("الندى"), "ن");
  assert.equal(monogram("Dr. karim fouad"), "K");
  assert.equal(monogram("El-Nada Clinic"), "N");
  assert.equal(monogram("ا"), "ا");
});

const hdr = (pack: string, data: SiteData, settings: Record<string, unknown> = {}) => {
  const t = THEME_TEMPLATES.find((x) => x.theme.pack === pack)!;
  return render(site(pack, settings), structuredClone(t.pages), data).find((f) => f.path === "index.html")!.body;
};

Deno.test("header: the clinic name is never cut, the CTA is icon-able, the short name is used on phones", () => {
  for (const pack of ["atelier", "noir", "clinical", "warm", "bold"]) {
    const h = hdr(pack, DATA_THIN_DERMA);
    assert.match(h, /<span class="brand-name">عيادة هالة للجلدية<\/span>/, pack);
    assert.ok(!/<span class="mk"[^>]*>ا</.test(h), pack + ": the alif of «ال» as monogram");
    const short = hdr(pack, DATA_THIN_DERMA, { short_name: "هالة" });
    assert.match(short, /<span class="bn-full">عيادة هالة للجلدية<\/span><span class="bn-short" aria-hidden="true">هالة<\/span>/, pack);
  }
  const brand = CSS3.match(/\.brand-name\{[^}]*\}/)![0];
  assert.ok(!/ellipsis|nowrap/.test(brand), brand);
  assert.match(CSS3, /\.top \.hd-cta:has\(\.ic\) span\{position:absolute/);
});

Deno.test("P0-2: only the tab panel's own heading hides in tabs; service names inside stay", () => {
  assert.ok(!CSS3.includes(".js .e-tabs .tp h3{display:none}"));
  assert.ok(CSS3.includes(".js .e-tabs .tp>h3{display:none}"));
});

Deno.test("overlay header floats only over a cover photo", () => {
  const noir = THEME_TEMPLATES.find((x) => x.theme.pack === "noir")!;
  const files = render(site("noir"), structuredClone(noir.pages), DATA_GAPS);
  const home = files.find((f) => f.path === "index.html")!.body;
  assert.match(home, /<body class="[^"]*\bov-cover\b/);
  const inner = files.find((f) => f.path !== "index.html" && f.path.endsWith("index.html") && !f.path.startsWith("privacy"))!.body;
  assert.ok(!/<body class="[^"]*\bov-cover\b/.test(inner));
  assert.match(CSS3, /\.ov-cover \.hd-overlay \.top\{position:absolute/);
});

Deno.test("phone bar: opaque and full width on every theme", () => {
  assert.ok(!CSS3.includes(".dock.float{"));
  assert.ok(!/\.dock\{[^}]*backdrop-filter/.test(CSS3));
  assert.match(CSS3, /body\.has-dock\{padding-bottom:calc\(4\.5rem \+ env\(safe-area-inset-bottom\)\)\}/);
});

Deno.test("P1-20: phones are shown nationally, links keep E.164", async () => {
  const { phoneShow, telUrl } = await import("../src/escape.ts");
  assert.equal(phoneShow("+201001234567"), "010 0123 4567");
  assert.equal(phoneShow("+20 2 3305 1122"), "02 3305 1122");
  assert.equal(phoneShow("+966501234567"), "+966501234567");
  assert.equal(telUrl("+201001234567"), "tel:+201001234567");
  const h = hdr("clinical", DATA_THIN_DERMA);
  assert.ok(h.includes("010 0123 4567") && !/>\+201001234567</.test(h));
});

Deno.test("examples: any node or list item, hints and unmet requires are listed; edits settle; «ده بتاعي» confirms", async () => {
  const { confirmExample, examplesIn, settleExamples } = await import("../src/examples.ts");
  const stat = { id: "s1", type: "stats", props: { items: [{ kind: "custom", value: 12000, label: { ar: "ابتسامة" }, example: true }, { kind: "rating" }] } } as Node;
  const eb = { id: "e1", type: "eyebrow", props: { text: { ar: "عرض ديسمبر" }, example: true } } as Node;
  const note = { id: "h1", type: "text", props: { text: { ar: "حط صور حالاتك هنا" }, hint: true } } as Node;
  const inst = { id: "t1", type: "text", props: { text: { ar: "تقسيط على 12 شهر" }, requires: "instalments" } } as Node;
  const list = examplesIn([stat, eb, note, inst], { facts: new Set(["rating"]), hints: true });
  assert.deepEqual(list.map((x) => x.kind), ["item", "sample", "hint", "needs"]);
  assert.deepEqual(list[3].missing, ["instalments"]);
  assert.equal(list[0].list, "items");
  // A typed text clears the node's flag and the template's per-vertical variants of that text.
  const p0 = { text: { ar: "عرض", v: { derma: { ar: "عرض بشرة" } } }, example: true, by_vertical: { derma: { text: { ar: "x" }, number: 2 } } };
  const typed = { ...p0, text: { ar: "عرض يناير" } };
  const out = settleExamples("eyebrow", p0, typed, { text: typed.text });
  assert.equal(out.example, undefined);
  assert.deepEqual(out.text, { ar: "عرض يناير" });
  assert.deepEqual(out.by_vertical, { derma: { number: 2 } });
  // A variant switch is not content.
  assert.equal(settleExamples("eyebrow", p0, { ...p0, variant: "line" }, { variant: "line" }).example, true);
  // A stat item's typed value makes that item the owner's.
  const items = [{ ...(stat.props!.items as Record<string, unknown>[])[0], value: 9000 }, { kind: "rating" }];
  assert.equal((settleExamples("stats", stat.props as never, { items }, { items }).items as Record<string, unknown>[])[0].example, undefined);
  // «ده بتاعي».
  assert.equal(confirmExample(eb.props as never).example, undefined);
  assert.equal((confirmExample(stat.props as never, { list: "items", item: 0 }).items as Record<string, unknown>[])[0].example, undefined);
});
