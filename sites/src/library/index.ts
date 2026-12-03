// The design-language library (spec 026): one folder per theme (`library/<theme>/`), one file per design, listed in
// the folder's `index.ts`, plus one home-page template per theme. Authoring guide: README.md. The fifty spec 025 designs
// and the three spec 025 templates are retired (their keys map to the theme that replaces them; the SQL rows are marked
// retired, never deleted, so old pages that copied them keep rendering).

import type { I18n } from "../types.ts";
import type { PageDraftV2 } from "../catalog.ts";
import type { ThemeKey } from "../themes/index.ts";
import type { Design, LibraryEntry, ThemeTemplate } from "./types.ts";
import { col, d, designPrefix, el, h, p, row, sec, T, withIds } from "./dsl.ts";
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
 * Example values (spec 026 NEEDS): every typed offer price, patient quote and payer / way to pay of the library is the
 * template's example until the owner edits it — `example: true` on the offer and on each testimonials / insurance item
 * (the editor warns before publish; see src/examples.ts). Marked here once, for designs, templates and landings alike.
 */
function markExamples(n: unknown): void {
  if (!n || typeof n !== "object") return;
  const x = n as { type?: string; props?: Record<string, unknown>; children?: unknown[]; sections?: unknown[]; header?: unknown; footer?: unknown };
  const p = x.props;
  if (p && x.type === "offer" && typeof p.price === "number") p.example = true;
  if (p && (x.type === "testimonials" || x.type === "insurance") && Array.isArray(p.items)) {
    for (const it of p.items) if (it && typeof it === "object") (it as Record<string, unknown>).example = true;
  }
  for (const c of [...(x.children ?? []), ...(x.sections ?? []), x.header, x.footer]) markExamples(c);
}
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
  p("هنكلمك قريب نأكد الميعاد. لو مستعجل كلّمنا على واتساب.", "We will call you soon to confirm. In a hurry? Message us on WhatsApp."),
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
