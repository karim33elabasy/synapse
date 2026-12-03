// The design-language library (spec 026): one folder per theme (`library/<theme>/`), one file per design, listed in
// the folder's `index.ts`, plus one home-page template per theme. Authoring guide: README.md. The fifty spec 025 designs
// and the three spec 025 templates are retired (their keys map to the theme that replaces them; the SQL rows are marked
// retired, never deleted, so old pages that copied them keep rendering).

import type { I18n } from "../types.ts";
import type { PageDraftV2 } from "../catalog.ts";
import type { ThemeKey } from "../themes/index.ts";
import type { Design, LibraryEntry, ThemeTemplate } from "./types.ts";
import { col, d, designPrefix, el, h, p, row, sec, T, withIds } from "./dsl.ts";
import { CLAIM_RULES } from "../claims.ts";
import { requiresOf } from "../honesty.ts";
import * as atelier from "./atelier/index.ts";
import * as clinical from "./clinical/index.ts";
import * as warm from "./warm/index.ts";
import * as bold from "./bold/index.ts";
import * as noir from "./noir/index.ts";

export type { Design, LibraryEntry, ThemeTemplate } from "./types.ts";
export { CATEGORIES } from "./types.ts";

interface ThemeFolder { DESIGNS: Design[]; home: ThemeTemplate; TEMPLATES?: ThemeTemplate[]; LANDINGS: unknown[] }
const BY_THEME: Record<ThemeKey, ThemeFolder> = { atelier, clinical, warm, bold, noir } as Record<ThemeKey, ThemeFolder>;

/**
 * Example values (spec 026 NEEDS, fix round honesty layer — src/honesty.ts): the template's sample content is marked
 * here once, for designs, templates and landings alike, so the published page never shows it until the owner edits or
 * confirms it (the editor badges it «مثال»):
 *   - a typed offer price → the offer; every testimonials / insurance (payers and ways to pay) item;
 *   - a stats item with its own number (custom value / text), a counter, a countdown;
 *   - a callout claiming a number or stars (not the live next free slot);
 *   - a paragraph that states a price («ج.م», «جنيه», "EGP") or says it is an example;
 *   - a typed Google rating / count on testimonials is dropped (the proof data is the only rating);
 *   - an authoring instruction in a text («اكتب سعر عيادتك», «ضع صور حالاتك هنا») becomes an editor-only hint;
 *   - an offer's «الأسعار هنا مثال» note becomes the fine print «السعر يبدأ من، والنهائي بعد الكشف».
 */
const FINE_PRINT = { ar: "السعر يبدأ من، والنهائي بعد الكشف.", en: "Starting price; the final price is set after the check-up." };
const AUTHORING = /(مثال[^]{0,40}(اكتب|حط|ضع|غيّر|غير))|((اكتب|حط|ضع)[^]{0,30}مثال)|ضع صور|حط صور|مكان حالتك|قبل النشر|\bput your\b|before publishing|\(example\)/i;
const SAYS_EXAMPLE = /مثال|\bexample\b/i;
const PRICE = /\d[\d,٬.]*\s*(ج\.?\s?م|جنيه|EGP|LE\b)|(EGP|ج\.م)\s*\d/;
const textOf = (v: unknown): string => (v && typeof v === "object" ? Object.values(v as Record<string, unknown>).filter((x) => typeof x === "string").join(" ") : "");
const LIVE = /أقرب ميعاد|أقرب موعد|next free|next available/i;

const LIMITED = /لفترة محدودة|لمدة محدودة|العرض ينتهي|limited[- ]time|limited offer/i;
const PAYS = /valU|InstaPay|إنستاباي|انستاباي|تقسيط|instalment|installment/i;
/**
 * Fix round 2 (critique P0-2): claims bound to facts. A template text, heading (not the H1), eyebrow or list / FAQ /
 * steps item whose words make a claim (src/claims.ts: WhatsApp, the map, insurance, consent, years, sterile
 * instruments, the same doctor, a written plan…) renders only when the clinic's data backs it (`requires`); a check list
 * that lost items to promises also lists the clinic's own switched-on promises («وعود العيادة»). Durations in process
 * steps are the template's guesses and go.
 */
// Fix round 3 (CRITIQUE3 P0-2): only DATA references are still bound by their words here (WhatsApp, the map, insurers,
// a rating, years, consent, instalments, a limited offer, shown prices) — they name data the clinic may lack. Every
// promise, device, duration or staff claim carries an explicit binding in the library itself (`needs`, `ex`,
// `by_fact`), enforced by test/fix3.test.ts over the broad patterns of claims.ts CLAIM_PATTERNS.
const BIND = CLAIM_RULES.filter((r) => r.what !== "a price" && !r.fact.startsWith("promise:"));
const needsOf = (t: string): string[] => [...new Set(BIND.filter((r) => r.re.test(t)).map((r) => r.fact))];
const deep = (v: unknown): string => typeof v === "string" ? v : Array.isArray(v) ? v.map(deep).join(" ") : v && typeof v === "object" ? Object.entries(v as Record<string, unknown>).filter(([k]) => k !== "link" && k !== "icon").map(([, x]) => deep(x)).join(" ") : "";
function bindClaims(type: string, p: Record<string, unknown>): void {
  if (type === "header" || type === "footer" || type === "buttons" || type === "button" || type === "testimonials" || type === "insurance") return;
  if (p.by_vertical && typeof p.by_vertical === "object") {
    for (const over of Object.values(p.by_vertical as Record<string, unknown>)) {
      if (!over || typeof over !== "object" || Array.isArray(over)) continue;
      const o = over as Record<string, unknown>;
      const had = "level" in o;
      if (!had && p.level !== undefined) o.level = p.level;
      bindClaims(type, o);
      if (!had) delete o.level;
    }
  }
  if ((type === "text" || type === "eyebrow" || (type === "heading" && p.level !== "h1")) && p.example !== true) {
    const need = needsOf(textOf(p.text) + " " + deep(p.v));
    if (need.length) p.requires = [...new Set([...requiresOf(p.requires), ...need])].slice(0, 6);
  }
  // A widget's own line (an FAQ aside, a callout value, a form intro): it moves under `by_fact`, so it shows only when
  // the clinic's facts back it.
  if (type !== "text" && type !== "eyebrow" && type !== "heading") {
    const cond: Record<string, Record<string, unknown>> = {};
    for (const [k, v] of Object.entries(p)) {
      if (k === "by_fact" || k === "by_vertical" || !v || typeof v !== "object" || Array.isArray(v) || typeof (v as Record<string, unknown>).ar !== "string") continue;
      const need = needsOf(textOf(v));
      if (!need.length) continue;
      (cond[need.join("+")] ??= {})[k] = v;
      delete p[k];
    }
    if (Object.keys(cond).length) p.by_fact = { ...cond, ...(p.by_fact as Record<string, unknown> ?? {}) };
  }
  if (type === "steps" && Array.isArray(p.items)) for (const it of p.items as Record<string, unknown>[]) if (it && typeof it === "object") delete it.time;
  for (const [k, v] of Object.entries(p)) {
    if (!Array.isArray(v) || k === "by_vertical") continue;
    let promised = false;
    for (const it of v) {
      if (!it || typeof it !== "object" || Array.isArray(it) || (it as Record<string, unknown>).example === true) continue;
      const o = it as Record<string, unknown>;
      if (requiresOf(o.requires).some((f) => f.startsWith("promise:"))) promised = true;
      const need = needsOf(deep(o));
      if (!need.length) continue;
      o.requires = [...new Set([...requiresOf(o.requires), ...need])].slice(0, 4);
    }
    if (type === "list" && k === "items" && promised && p.promises === undefined) {
      p.promises = true;
      p.limit = Math.min(12, Math.max(3, v.length));
    }
  }
}

export function markExamples(n: unknown): void {
  if (!n || typeof n !== "object") return;
  const x = n as { type?: string; props?: Record<string, unknown>; children?: unknown[]; sections?: unknown[]; header?: unknown; footer?: unknown };
  const p = x.props;
  if (p && p.example !== true && p.hint === undefined) {
    if (x.type === "offer" && typeof p.price === "number" && p.offer_example !== true) p.example = true;
    if (x.type === "offer" && SAYS_EXAMPLE.test(textOf(p.note))) p.note = { ...FINE_PRINT };
    if ((x.type === "testimonials" || x.type === "insurance") && Array.isArray(p.items)) {
      for (const it of p.items) if (it && typeof it === "object") (it as Record<string, unknown>).example = true;
    }
    if (x.type === "testimonials") {
      delete p.rating;
      delete p.count;
    }
    if (x.type === "stats" && Array.isArray(p.items)) {
      for (const it of p.items as Record<string, unknown>[]) {
        if (it && typeof it === "object" && (it.kind === "custom" || it.value !== undefined || it.text !== undefined) && !["rating", "years", "cases"].includes(String(it.kind))) it.example = true;
      }
    }
    // Payment-method claims (valU, InstaPay, instalments) in FAQ answers, list items and steps are the template's, not
    // the clinic's: the item hides on publish until the owner confirms it (critique P0-4).
    if (x.type !== "testimonials" && x.type !== "insurance") {
      for (const v of Object.values(p)) {
        if (!Array.isArray(v)) continue;
        for (const it of v) if (it && typeof it === "object" && !Array.isArray(it) && PAYS.test(JSON.stringify(it))) (it as Record<string, unknown>).example = true;
      }
    }
    // «لفترة محدودة» / "limited offer" is true only while the owner runs an offer with an end date.
    if ((x.type === "eyebrow" || x.type === "text" || x.type === "badge") && p.requires === undefined && LIMITED.test(textOf(p.text) + " " + textOf(p.tag) + " " + textOf(p.label))) p.requires = "offer";
    if (x.type === "counter" || x.type === "countdown") p.example = true;
    if (x.type === "callout" && p.live !== "next" && !LIVE.test(textOf(p.label)) && (p.stars === true || /\d/.test(textOf(p.value)))) p.example = true;
    if (x.type === "text") {
      const t = textOf(p.text);
      if (AUTHORING.test(t)) p.hint = true;
      else if (PRICE.test(t) || SAYS_EXAMPLE.test(t)) p.example = true;
      else if (PAYS.test(t) && p.requires === undefined) p.requires = "instalments";
    }
    // A section heading that promises instalments (never the page's H1: a page keeps its one H1; the library rewrites it).
    if (x.type === "heading" && p.level !== "h1" && p.requires === undefined && PAYS.test(textOf(p.text))) p.requires = "instalments";
    bindClaims(x.type ?? "", p);
  }
  for (const c of [...(x.children ?? []), ...(x.sections ?? []), x.header, x.footer]) markExamples(c);
}
/** Fix round 3: the library as authored, before the automatic marks (library/audit.ts checks EXPLICIT bindings). */
export const RAW_LIBRARY = Object.values(BY_THEME).map((t) => structuredClone({
  designs: t.DESIGNS.map((d) => ({ key: d.key, section: d.section })),
  templates: [t.home, ...(t.TEMPLATES ?? [])].map((tpl) => ({ key: tpl.key, pages: tpl.pages.map((pg) => ({ slug: pg.slug, draft: pg.draft })) })),
  landings: (t.LANDINGS as { key: string; draft: unknown }[]).map((l) => ({ key: l.key, draft: l.draft })),
}));
for (const t of Object.values(BY_THEME)) {
  for (const d of t.DESIGNS) markExamples(d.section);
  for (const tpl of [t.home, ...(t.TEMPLATES ?? [])]) for (const pg of tpl.pages) markExamples(pg.draft);
  for (const l of t.LANDINGS as { draft: unknown }[]) markExamples(l.draft);
}

/** Every design, theme by theme (atelier, clinical, warm, bold, noir), in folder order. */
export const DESIGNS: Design[] = Object.values(BY_THEME).flatMap((t) => t.DESIGNS);

const FAMILY: Record<ThemeKey, LibraryEntry["family"]> = { atelier: "clean", clinical: "clean", warm: "soft", bold: "bold", noir: "bold" };

/** The library as rows (ids assigned: `<theme initial><n>x…`, unique across the library). */
export const LIBRARY_ALL: LibraryEntry[] = DESIGNS.map((e) => ({
  key: e.key, name: e.name, category: e.category, vertical: e.vertical, tags: e.tags, theme: e.theme, pattern: e.pattern, family: FAMILY[e.theme],
  section: withIds(e.section, designPrefix(e.theme, e.key)),
}));

/** The whole-site templates (`site_templates`): each theme's home template first (in theme order), then its vertical
 * templates (dental, internal medicine, pediatrics, physio…). Every template is multi-page; applying one creates every page. */
export const THEME_TEMPLATES: ThemeTemplate[] = [
  ...Object.values(BY_THEME).map((t) => t.home),
  ...Object.values(BY_THEME).flatMap((t) => (t.TEMPLATES ?? []).filter((x) => x.key !== t.home.key)),
];

/** Spec 025 library keys (retired) → the theme whose designs replace them (via their style family). */
export const LEGACY_LIBRARY_THEME: Record<string, ThemeKey> = {
  hero_gradient: "bold", hero_split_stats: "clinical", hero_image_overlay: "bold", services_cards: "clinical",
  doctors_grid: "warm", stats_band: "bold", offer_countdown: "warm", testimonials_cards: "clinical",
  before_after_pairs: "clinical", faq_split: "clinical", contact_map: "clinical", cta_band: "warm",
  features_icons: "warm", specialties_chips: "warm", booking_split: "bold", code_full: "clinical",
  hero_image_end: "clinical", hero_image_start: "warm", hero_video: "bold", hero_center_form: "warm",
  hero_doctor: "bold", services_prices: "clinical", services_tabs: "warm", services_featured: "bold",
  doctors_carousel: "bold", doctor_spotlight: "warm", stats_cards: "warm", insurance_logos: "clinical",
  certificates: "warm", offer_band_countdown: "bold", price_table: "clinical", package_compare: "bold",
  testimonials_wall: "warm", before_after_slider: "bold", review_stars: "clinical", faq_centered: "warm",
  steps_process: "bold", steps_timeline: "warm", contact_map_hours: "clinical", contact_whatsapp_band: "warm",
  cta_centered: "bold", cta_split_card: "clinical", pediatrics_welcome: "warm", derma_treatments: "warm",
  dental_smile: "bold", physio_conditions: "clinical", header_cta: "clinical", header_dark: "bold",
  footer_columns: "bold", footer_minimal: "warm",
};
/** Spec 025 site templates (retired) → the theme of their replacement (`general` → clinical, the default). */
export const LEGACY_TEMPLATE_THEME: Record<string, ThemeKey> = { general: "clinical", dental: "clinical", landing_offer: "bold" };

// ------------------------------------------------------------------------------------------------ page templates
/** A page template: a NEW page made of designs (the editor's Pages tab), here one landing page per theme. */
export interface PageTemplate {
  key: string;
  name: I18n;
  description: I18n;
  kind: "page" | "landing";
  slug: string;
  title: I18n;
  theme: ThemeKey;
  keys: string[];
  draft: PageDraftV2;
}

const thanks = sec({ anchor: "thanks" }, d({ pad: "airy" }), [row("1", [col([
  h("h1", "وصلنا طلبك، {accent:شكرًا}.", "We have your request, {accent:thank you}."),
  { ...p("هنكلمك قريب نأكد الميعاد. لو مستعجل اتصل بينا.", "We will call you soon to confirm. In a hurry? Call us."),
    props: { text: T("هنكلمك قريب نأكد الميعاد. لو مستعجل اتصل بينا.", "We will call you soon to confirm. In a hurry? Call us."),
      by_fact: { whatsapp: { text: T("هنكلمك قريب نأكد الميعاد. لو مستعجل كلّمنا على واتساب.", "We will call you soon to confirm. In a hurry? Message us on WhatsApp.") } } } },
  el("buttons", { items: [{ label: T("كلّمنا واتساب", "WhatsApp us"), link: "@whatsapp", variant: "whatsapp_fill" }, { label: T("الرئيسية", "Home"), link: "/", variant: "outline" }], fallback: true }),
], d({ gap: 5, maxw: 720 }))])]);

/** Page templates (the editor's Pages tab): each theme's ad landing pages (curated, `chrome: "minimal"`), then the
 * thank-you page. */
export const PAGE_TEMPLATES: PageTemplate[] = [
  ...Object.values(BY_THEME).flatMap((t) => t.LANDINGS as PageTemplate[]),
  {
    key: "p_thanks", theme: "clinical", kind: "page", slug: "thanks", name: T("صفحة شكرًا", "Thank-you page"),
    description: T("بعد الطلب: تأكيد وواتساب.", "After a request: confirmation and WhatsApp."), title: T("شكرًا", "Thank you"), keys: [],
    draft: { schema: 2, sections: [withIds(thanks, "t")], page: { noindex: true } },
  },
];
