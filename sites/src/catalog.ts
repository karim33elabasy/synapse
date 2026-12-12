// Builder v2 catalogue (spec 025): the ONE place that says what a page tree may hold. The validator (schema2.ts), the
// renderer (render2.ts), the AI check (ai2.ts), the SQL lists (build_schema.mjs → migration) and the editor's panels
// (sites/editor) are all generated from these definitions. Pure data: no DOM, no Node or Worker APIs.
//
// Tree: page → section → row → column → element | widget (contracts/builder-v2.md).
//   * a section holds 1..MAX rows; a row holds exactly the columns its layout names; a column holds elements and
//     widgets; nothing else nests (no section in section, row in row, column in column).
//   * every node: {id, type, props?, style?, children?}; ids `^[a-z0-9]{1,12}$`, unique in the page.
//   * styling is a typed object (STYLE_KEYS) per breakpoint, desktop first, cascading down to tablet and phone; it is
//     compiled to generated classes in the page's CSS file, never to inline style attributes.

import type { I18n } from "./types.ts";
import type { Field as FieldV1 } from "./library1.ts";
import { LIBRARY } from "./library1.ts";

// ------------------------------------------------------------------------------------------------ fields
/** A field of an element / widget. v1 kinds keep their meaning; v2 adds the kinds below. `label` is for the editor. */
export type Field2 = (
  | FieldV1
  /** Text by language with the small safe markup of rich.ts (bold, italic, underline, links, lists, theme colour). */
  | { k: "rich"; max: number }
  /** Whole number in a range. */
  | { k: "int"; min: number; max: number }
  /** One row of the clinic's data by id (doctor, service, branch). */
  | { k: "ref"; of: "doctors" | "services" | "branches" }
  /** `YYYY-MM-DDTHH:MM` (the clinic's local time; the countdown shows the date when its script does not run). */
  | { k: "datetime" }
  /** A link: https URL, tel:, mailto:, `/slug` (a page of the site), `#anchor`, or an action `@book|@call|@whatsapp|@map`. */
  | { k: "link" }
  /** A colour: a theme token (COLOR_TOKENS) or `#rrggbb`. */
  | { k: "color" }
  /** One of the fixed icons (ICON_NAMES). */
  | { k: "icon" }
  /** Video id of an allow-listed provider (checked against the sibling `provider`). */
  | { k: "vid" }
  /** A short code: QR / short-link code of this site. */
  | { k: "code" }
  /** An anchor id `^[a-z][a-z0-9-]{0,30}$`. */
  | { k: "anchor" }
  /** Free plain string (not translated) with a pattern, e.g. a map query is a text map instead. */
  | { k: "plain"; max: number; pattern?: string }
  /** Spec 026: a hotlinked starter photo of the official Unsplash API with its attribution (src/stock.ts). */
  | { k: "stock" }
  /** Infra round: the site's redirects (src/redirects.ts), home page settings only. */
  | { k: "redirects" }
  /** Spec 030: the https address of a page shown in a sandboxed frame (src/embed.ts). */
  | { k: "embed" }
) & { label?: I18n };

const L = (ar: string, en: string): I18n => ({ ar, en });
const t = (max: number, ar: string, en: string, multiline = false): Field2 => ({ k: "text", max, multiline, label: L(ar, en) });
const rich = (max: number, ar: string, en: string): Field2 => ({ k: "rich", max, label: L(ar, en) });
const b = (ar: string, en: string): Field2 => ({ k: "bool", label: L(ar, en) });
const e = (values: readonly string[], ar: string, en: string): Field2 => ({ k: "enum", values, label: L(ar, en) });
const n = (min: number, max: number, ar: string, en: string): Field2 => ({ k: "int", min, max, label: L(ar, en) });
const img = (ar = "صورة", en = "Image"): Field2 => ({ k: "image", label: L(ar, en) });
const link = (ar = "الرابط", en = "Link"): Field2 => ({ k: "link", label: L(ar, en) });
const ic = (ar = "أيقونة", en = "Icon"): Field2 => ({ k: "icon", label: L(ar, en) });
const stock = (ar = "صورة مبدئية (Unsplash)", en = "Starter photo (Unsplash)"): Field2 => ({ k: "stock", label: L(ar, en) });
const list = (max: number, of: Record<string, Field2>, ar: string, en: string): Field2 =>
  ({ k: "list", max, of: of as Record<string, FieldV1>, label: L(ar, en) });

// ------------------------------------------------------------------------------------------------ tokens
export const BREAKPOINTS = ["desktop", "tablet", "phone"] as const;
export type Bp = (typeof BREAKPOINTS)[number];
/** Media queries (desktop first: tablet and phone override what is above them) and the preview device widths. */
export const BP_MEDIA: Record<Bp, string | null> = {
  desktop: null,
  tablet: "(max-width:1023.98px)",
  phone: "(max-width:639.98px)",
};
export const BP_DEVICE: Record<Bp, number> = { desktop: 1280, tablet: 768, phone: 390 };

/** Spacing steps (px) for padding, margin and gaps: style values are indexes into this list. */
export const SPACE = [0, 4, 8, 12, 16, 24, 32, 40, 48, 64, 80, 96, 128] as const;
export const FONT_SIZES = ["xs", "sm", "md", "lg", "xl", "2xl", "3xl", "4xl", "5xl"] as const;
export const FONT_WEIGHTS = [400, 500, 600, 700, 800] as const;
export const RADII = ["none", "sm", "md", "lg", "xl", "full"] as const;
export const SHADOWS = ["none", "sm", "md", "lg", "xl"] as const;
export const ANIMATIONS = ["none", "fade", "fade-up", "fade-start", "zoom"] as const;
/** Spec 026: aspect ratios of image slots and frames. */
export const ASPECTS = ["1:1", "4:5", "3:4", "3:2", "4:3", "16:9", "16:10", "9:16", "5:4", "21:9"] as const;
/** Spec 026: art plates (generated SVG compositions shown in an empty image slot); `auto` = the theme's. */
export const PLATES = ["auto", "arch", "rings", "grid", "mono", "grain", "stripe", "frame"] as const;
/** Extra classes a node may carry (fixed list, defined in css2.ts). */
export const CLASSES = ["lift", "glass", "pill", "balance", "nowrap", "muted-links", "underline-links", "uppercase", "carousel",
  /** Decorative backgrounds drawn from the palette (library refresh): dot / line pattern, soft glow, a colour band at the end. */
  "dots", "grid", "glow", "split",
  /** Card looks: no frame (flat) or a soft shadow without a frame (raised). */
  "flat", "raised",
  /** Spec 026 composition primitives: ruled lists, a two-column list, overlaps (a small card over an image's corner, end
   * or top), bleeds to the page edge, a sticky intro column, film grain, a horizontal snap row, tabular numbers, a split
   * header row, a dark surface, a vertical Latin caption, pretty wrapping, the hero picture's quiet zoom on load. */
  "hairline-list", "cols-2", "nx-strip", "numbered", "overlap-corner", "overlap-end", "overlap-top", "bleed-start", "bleed-end", "sticky-intro",
  "grain", "snap-row", "tabular", "split-head", "dark", "vcap", "pretty", "hero-scale", "backdrop",
  /** Fix round 2: a landing hero's treatment photo (a 220 px band on phones); Clinical's ruled schedule / price ledger. */
  "sell-photo", "ledger",
  /** Fix round 2: Bold's home poster — oversized type, hard blocks (the theme draws it). */
  "poster"] as const;
/** Spec 026: classes kept only so old pages render; the editor hides them and the AI may not use them. */
export const DEPRECATED_CLASSES = ["glass", "glow", "dots", "grid", "split", "carousel"] as const;
/** Theme colour tokens (CSS variables of the site stylesheet). */
export const COLOR_TOKENS = ["primary", "accent", "text", "muted", "bg", "surface", "soft", "line", "on-primary", "success", "danger", "white", "black"] as const;
/** A named brand swatch of the site (`theme.swatches`), referenced as `sw-<name>`. */
export const SWATCH_REF = /^sw-[a-z0-9]{1,12}$/;
export const HEX = /^#[0-9a-fA-F]{6}$/;

/** Row layouts: column fractions. Rows stack on phone by default; 3+ columns go two per line on tablet. */
export const LAYOUTS: Record<string, number[]> = {
  "1": [1],
  "1-1": [1, 1],
  "1-1-1": [1, 1, 1],
  "1-1-1-1": [1, 1, 1, 1],
  "2-1": [2, 1],
  "1-2": [1, 2],
  "3-1": [3, 1],
  "1-3": [1, 3],
  "1-2-1": [1, 2, 1],
  // Spec 026: the asymmetric splits of the 12-column grid (7/5, 5/7, 8/4, 4/8).
  "7-5": [7, 5],
  "5-7": [5, 7],
  "8-4": [8, 4],
  "4-8": [4, 8],
};

// ------------------------------------------------------------------------------------------------ style model
/** Value checks of one breakpoint's style. Unknown keys are refused. */
export type StyleCheck =
  | { k: "step" } // index into SPACE
  | { k: "int"; min: number; max: number }
  | { k: "enum"; values: readonly (string | number)[] }
  | { k: "bool" }
  | { k: "color" }
  | { k: "width" } // "auto" | "full" | 10..100 (percent)
  | { k: "bg" };

/** The typed style of one breakpoint. `group` is the editor panel the key belongs to. */
export const STYLE_KEYS: Record<string, StyleCheck & { group: string; label: I18n }> = {
  pt: { k: "step", group: "spacing", label: L("مسافة أعلى", "Padding top") },
  pb: { k: "step", group: "spacing", label: L("مسافة أسفل", "Padding bottom") },
  ps: { k: "step", group: "spacing", label: L("مسافة البداية", "Padding start") },
  pe: { k: "step", group: "spacing", label: L("مسافة النهاية", "Padding end") },
  mt: { k: "step", group: "spacing", label: L("هامش أعلى", "Margin top") },
  mb: { k: "step", group: "spacing", label: L("هامش أسفل", "Margin bottom") },
  gap: { k: "step", group: "spacing", label: L("المسافة بين العناصر", "Gap") },
  w: { k: "width", group: "size", label: L("العرض", "Width") },
  maxw: { k: "int", min: 160, max: 1600, group: "size", label: L("أقصى عرض", "Max width") },
  minh: { k: "int", min: 0, max: 1200, group: "size", label: L("أقل ارتفاع", "Min height") },
  minvh: { k: "int", min: 0, max: 100, group: "size", label: L("أقل ارتفاع (% من الشاشة)", "Min height (% screen)") },
  align: { k: "enum", values: ["start", "center", "end"], group: "layout", label: L("المحاذاة", "Alignment") },
  valign: { k: "enum", values: ["start", "center", "end", "stretch"], group: "layout", label: L("المحاذاة الرأسية", "Vertical alignment") },
  stack: { k: "bool", group: "layout", label: L("أعمدة فوق بعض", "Stack columns") },
  reverse: { k: "bool", group: "layout", label: L("عكس الترتيب", "Reverse order") },
  order: { k: "int", min: 0, max: 12, group: "layout", label: L("الترتيب", "Order") },
  /** Columns of a widget's own grid (services, doctors, gallery…) on this breakpoint only (not cascading). */
  cols: { k: "int", min: 1, max: 4, group: "layout", label: L("أعمدة القائمة", "List columns") },
  hide: { k: "bool", group: "layout", label: L("إخفاء", "Hide") },
  fs: { k: "enum", values: FONT_SIZES, group: "type", label: L("حجم الخط", "Font size") },
  fw: { k: "enum", values: FONT_WEIGHTS, group: "type", label: L("سُمك الخط", "Weight") },
  lh: { k: "enum", values: ["tight", "normal", "loose"], group: "type", label: L("تباعد الأسطر", "Line height") },
  color: { k: "color", group: "type", label: L("لون النص", "Text colour") },
  bg: { k: "bg", group: "background", label: L("الخلفية", "Background") },
  bw: { k: "int", min: 0, max: 8, group: "border", label: L("سُمك الإطار", "Border width") },
  bc: { k: "color", group: "border", label: L("لون الإطار", "Border colour") },
  bs: { k: "enum", values: ["solid", "dashed"], group: "border", label: L("نوع الإطار", "Border style") },
  r: { k: "enum", values: RADII, group: "border", label: L("استدارة الأركان", "Corner radius") },
  sh: { k: "enum", values: SHADOWS, group: "border", label: L("الظل", "Shadow") },
  // Spec 026 design language: roles of the theme, never values.
  ff: { k: "enum", values: ["head", "body", "num"], group: "type", label: L("خط", "Font role") },
  ls: { k: "enum", values: ["tight", "normal", "wide"], group: "type", label: L("تباعد الحروف (لاتيني)", "Letter spacing (Latin)") },
  tw: { k: "enum", values: ["balance", "pretty"], group: "type", label: L("توزيع السطور", "Line wrapping") },
  nums: { k: "enum", values: ["tabular"], group: "type", label: L("أرقام جدولية", "Tabular numbers") },
  ar: { k: "enum", values: ASPECTS, group: "size", label: L("النسبة", "Aspect ratio") },
  mask: { k: "enum", values: ["none", "arch", "round", "blob"], group: "border", label: L("إطار الصورة", "Image frame") },
  treat: { k: "enum", values: ["none", "natural", "mono", "duotone", "cinematic"], group: "background", label: L("معالجة الصورة", "Image treatment") },
  pad: { k: "enum", values: ["tight", "normal", "airy", "bleed"], group: "spacing", label: L("إيقاع السكشن", "Section rhythm") },
  rule: { k: "enum", values: ["top", "bottom", "both"], group: "border", label: L("خط رفيع", "Hairline") },
};

/** The background object (`bg`): colour, gradient, picture of the site's media with focal point and overlay. */
export const BG_KEYS = ["color", "grad", "img", "stock", "fx", "fy", "size", "fixed", "overlay", "ov"] as const;
export const BG_SIZES = ["cover", "contain", "auto"] as const;

/** Keys of `style` itself (besides the three breakpoints). */
export const STYLE_TOP = ["desktop", "tablet", "phone", "anim", "delay", "cls", "sticky"] as const;
export interface StyleProps {
  pt?: number; pb?: number; ps?: number; pe?: number; mt?: number; mb?: number; gap?: number;
  w?: "auto" | "full" | number; maxw?: number; minh?: number; minvh?: number;
  align?: "start" | "center" | "end"; valign?: "start" | "center" | "end" | "stretch";
  stack?: boolean; reverse?: boolean; order?: number; hide?: boolean; cols?: number;
  fs?: (typeof FONT_SIZES)[number]; fw?: (typeof FONT_WEIGHTS)[number]; lh?: "tight" | "normal" | "loose"; color?: string;
  bg?: Background; bw?: number; bc?: string; bs?: "solid" | "dashed"; r?: (typeof RADII)[number]; sh?: (typeof SHADOWS)[number];
  ff?: "head" | "body" | "num"; ls?: "tight" | "normal" | "wide"; tw?: "balance" | "pretty"; nums?: "tabular";
  ar?: (typeof ASPECTS)[number]; mask?: "none" | "arch" | "round" | "blob"; treat?: "none" | "natural" | "mono" | "duotone" | "cinematic";
  pad?: "tight" | "normal" | "airy" | "bleed"; rule?: "top" | "bottom" | "both";
}
export interface Background {
  color?: string;
  /** Linear gradient: two colours and an angle in degrees. */
  grad?: { from: string; to: string; angle: number };
  /** A media path of the site (`/media/<32 hex>.<ext>`). */
  img?: string;
  /** Spec 026: a hotlinked Unsplash starter photo (used when `img` is not set). */
  stock?: import("./stock.ts").Stock;
  /** Focal point in percent (0–100), default 50 / 50. */
  fx?: number;
  fy?: number;
  size?: (typeof BG_SIZES)[number];
  fixed?: boolean;
  /** Overlay colour over the picture and its opacity in percent (0–90). */
  overlay?: string;
  ov?: number;
}
export interface Style {
  desktop?: StyleProps;
  tablet?: StyleProps;
  phone?: StyleProps;
  anim?: (typeof ANIMATIONS)[number];
  /** Animation delay in ms (0–1200). */
  delay?: number;
  cls?: (typeof CLASSES)[number][];
  /** Sections only: stays on top while scrolling (a header). */
  sticky?: boolean;
}

// ------------------------------------------------------------------------------------------------ nodes
export interface Node {
  id: string;
  type: string;
  props?: Record<string, unknown>;
  style?: Style;
  children?: Node[];
}

/** Page settings (`draft.page`). */
export interface PageSettings {
  seo_title?: I18n;
  seo_desc?: I18n;
  og_image?: string;
  noindex?: boolean;
  /** Site header / footer on this page: `full` (default; landing pages default to `minimal`), `minimal` (logo + call), `none`. */
  chrome?: "full" | "minimal" | "none";
  /** The phone action bar (call / WhatsApp / book). Default on. */
  dock?: boolean;
  /** Fix round (home page only): the clinic's specialty when the owner sets it (editor › Settings); else inferred. */
  vertical?: string;
  /** Fix round 2 (landings): the clinic service this page sells — the owner's pick (an id) … */
  sells_service?: string;
  /** … else the template's keywords (a regex source over the services' names). */
  sells_match?: string;
  /** Fix round 3: the template's vertical (a dental landing never sells a derma service). */
  sells_vertical?: string;
  /** Fix round 3: a bundle landing (exam + X-ray + cleaning): priced only by the owner's own offer price. */
  sells_bundle?: boolean;
  /** Spec 030: `false` keeps this page out of the header's automatic menu. */
  nav?: boolean;
  /** Spec 030 (home page only, site-wide): the browser-tab icon — a picture of the site's library (else the logo). */
  favicon?: string;
  /** Spec 030 (home page only, site-wide): Google Analytics 4 measurement id (`G-XXXXXXXX`). */
  ga4?: string;
  /** Spec 030 (home page only, site-wide): Google Search Console verification token (the meta tag's content). */
  gsc?: string;
  /** Infra round (home page only, site-wide): old address → new address rules (src/redirects.ts). */
  redirects?: { from: string; to: string; code: 301 | 302 }[];
}

/** A v2 page draft. `header` / `footer` are the site's global blocks and live on the home page only. */
export interface PageDraftV2 {
  schema: 2;
  sections: Node[];
  page?: PageSettings;
  header?: Node;
  footer?: Node;
}

export const PAGE_KEYS2 = ["schema", "sections", "page", "header", "footer"] as const;
export const PAGE_SETTINGS: Record<string, Field2> = {
  seo_title: t(70, "عنوان الصفحة في جوجل", "SEO title"),
  seo_desc: t(160, "وصف الصفحة في جوجل", "SEO description", true),
  og_image: img("صورة المشاركة", "Social image"),
  noindex: b("إخفاء من محركات البحث", "Hide from search engines"),
  chrome: e(["full", "minimal", "none"], "الهيدر والفوتر", "Header and footer"),
  dock: b("شريط الاتصال في الموبايل", "Phone action bar"),
  vertical: e(["dental", "derma", "pediatrics", "physio", "eye", "ivf", "general", "polyclinic"], "تخصص العيادة", "Clinic specialty"),
  sells_service: { k: "ref", of: "services", label: L("الخدمة اللي الصفحة بتبيعها", "The service this page sells") },
  sells_match: { k: "plain", max: 160, label: L("كلمات الخدمة (من القالب)", "Service keywords (from the template)") },
  sells_vertical: e(["dental", "derma", "pediatrics", "physio", "eye", "ivf", "general", "polyclinic"], "تخصص الصفحة (من القالب)", "Page specialty (from the template)"),
  sells_bundle: b("باقة بسعر العرض بتاعك", "A bundle priced by your own offer"),
  nav: b("تظهر في قائمة الموقع", "Shown in the site menu"),
  favicon: img("أيقونة التبويب (favicon)", "Browser-tab icon (favicon)"),
  ga4: { k: "plain", max: 20, pattern: "^G-[A-Z0-9]{4,16}$", label: L("Google Analytics 4 (G-…)", "Google Analytics 4 (G-…)") },
  gsc: { k: "plain", max: 100, pattern: "^[A-Za-z0-9_-]{20,100}$", label: L("كود تأكيد Google Search Console", "Google Search Console verification") },
  redirects: { k: "redirects", label: L("تحويل العناوين", "Redirects") },
};

/** Limits (contracts/builder-v2.md). */
export const LIMITS = {
  sections: 60,
  rowsPerSection: 12,
  itemsPerColumn: 30,
  nodesPerPage: 800,
  /** Bytes of one page draft (same as the SQL check of site_pages.draft). */
  draftBytes: 200_000,
  /** HTML + CSS + JS of one page before images (SC: < 200 KB). */
  pageBytes: 200 * 1024,
} as const;

export type NodeKind = "section" | "row" | "column" | "element" | "widget";
/** The editor's two palettes (Phase B UI, spec 025 "UI direction"): «أدوات البناء» and «ويدجتس العيادة». */
export type Palette = "build" | "clinic";
/** Tile groups inside a palette, in order (small uppercase headings over a 2-column grid of tiles). */
export const GROUPS: { key: string; palette: Palette; label: I18n }[] = [
  { key: "basic", palette: "build", label: L("أساسي", "Basic") },
  { key: "structure", palette: "build", label: L("الهيكل", "Structure") },
  { key: "media", palette: "build", label: L("وسائط", "Media") },
  { key: "interactive", palette: "build", label: L("تفاعلي", "Interactive") },
  { key: "advanced", palette: "build", label: L("متقدم", "Advanced") },
  { key: "clinic", palette: "clinic", label: L("بيانات العيادة", "Clinic data") },
  { key: "actions", palette: "clinic", label: L("حجز وتواصل", "Actions") },
  { key: "trust", palette: "clinic", label: L("ثقة وآراء", "Trust") },
  { key: "site", palette: "clinic", label: L("الموقع", "Site") },
];
export type Group = "basic" | "structure" | "media" | "interactive" | "advanced" | "clinic" | "actions" | "trust" | "site";

export interface NodeDef {
  type: string;
  kind: NodeKind;
  palette: Palette;
  /** Tile group in the palette (GROUPS); always set (literal or GROUP_OF below). */
  group?: Group;
  label: I18n;
  /** The palette tile's line icon (a name of TILE_ICONS; the editor draws its own line-icon set). */
  icon: string;
  props: Record<string, Field2>;
  /** Props a new node starts with (the editor's "drag in" default). */
  defaults: Record<string, unknown>;
  /** Clinic data the widget reads (empty data hides it, never blocks a publish). */
  reads?: string[];
  /** v1 section type this widget renders like (same fields, same HTML inside). */
  v1?: string;
  /** Needs a page script (`ui` = assets/ui.js, `form`, `booking`). */
  script?: ("ui" | "form" | "booking")[];
  /** Frames it may load (CSP frame-src keys of EMBEDS; `code` = the site's own code origin). */
  frames?: (keyof typeof EMBEDS | "code")[];
  /** Shows people / their words: publishing needs a consent per item (SEC-022). */
  consent?: boolean;
  /** The AI may write it (no pictures of people, no consent items). */
  ai?: boolean;
}

/** Allow-listed embed providers: the only frames a page can hold (sandboxed, click to load, CSP frame-src per page). */
export const EMBEDS = {
  youtube: { host: "https://www.youtube-nocookie.com", id: /^[A-Za-z0-9_-]{11}$/ },
  vimeo: { host: "https://player.vimeo.com", id: /^[0-9]{6,12}$/ },
  gmaps: { host: "https://www.google.com", id: /^.*$/ },
} as const;

const sec = (type: string, label: I18n, icon: string, props: Record<string, Field2>, defaults: Record<string, unknown>, kind: NodeKind, palette: Palette): NodeDef =>
  ({ type, kind, palette, group: "structure", label, icon, props, defaults });

/** v1 widget: the v1 section's fields (same validation, same HTML inside), labels from the editor's field list. */
function v1(type: string, label: I18n, icon: string, extra: Partial<NodeDef> = {}, more: Record<string, Field2> = {}): NodeDef {
  const props: Record<string, Field2> = { ...(LIBRARY[type].fields as Record<string, Field2>), ...more };
  return { type, kind: "widget", palette: "clinic", group: "clinic", label, icon, props, defaults: {}, v1: type, ai: true, ...extra };
}

export const BUTTON_VARIANTS = ["primary", "secondary", "outline", "ghost", "white", "whatsapp", "whatsapp_fill", "link"] as const;
export const SOCIAL = ["facebook", "instagram", "tiktok", "youtube", "x", "linkedin", "snapchat", "whatsapp"] as const;
export const ICON_NAMES = [
  "phone", "whatsapp", "pin", "clock", "check", "menu", "globe", "calendar", "tooth", "plus", "star", "user", "arrow",
  "heart", "shield", "smile", "sparkle", "award", "stethoscope", "baby", "eye", "bone", "pill", "syringe", "chat", "mail",
  "play", "quote", "users", "map", "car", "wallet", "card", "info", "leaf", "home", "bolt", "thumb",
  "facebook", "instagram", "tiktok", "youtube", "x", "linkedin", "snapchat",
  // Spec 026 (Phosphor): more clinic glyphs.
  "seal-check", "calendar-check", "translate", "first-aid", "drop", "walk", "check-circle", "map-pin-line", "hand-heart", "clock-countdown",
  "currency", "phone-call", "chat-dots", "magic-wand", "arrow-left", "arrow-up-left",
] as const;

const buttonProps = {
  label: t(40, "النص", "Label"),
  link: link(),
  variant: e(BUTTON_VARIANTS, "الشكل", "Style"),
  size: e(["sm", "md", "lg"], "الحجم", "Size"),
  icon: ic(),
  full: b("بعرض العمود", "Full width"),
};

export const NODES: Record<string, NodeDef> = {
  // ---------------------------------------------------------------- layout
  section: sec("section", L("سكشن", "Section"), "plus", {
    anchor: { k: "anchor", label: L("معرّف الرابط (#)", "Anchor id") },
    menu: t(28, "اسمه في القائمة", "Menu label"),
    width: e(["boxed", "wide", "full"], "عرض المحتوى", "Content width"),
    tone: e(["light", "dark"], "لون النص", "Text tone"),
    // Spec 026: the surface of the section from the theme (page, sunken, raised or the dark band) and a cover row (the
    // first row becomes the full-bleed picture behind the others: cinematic heroes).
    surface: e(["default", "sunken", "surface", "dark"], "الخلفية من الثيم", "Theme surface"),
    cover: b("أول صف خلفية للسكشن", "First row is the cover"),
  }, { width: "boxed" }, "section", "build"),
  row: sec("row", L("صف", "Row"), "menu", {
    layout: e(Object.keys(LAYOUTS), "توزيع الأعمدة", "Columns"),
  }, { layout: "1" }, "row", "build"),
  column: sec("column", L("عمود", "Column"), "menu", {}, {}, "column", "build"),

  // ---------------------------------------------------------------- elements ("أدوات البناء")
  heading: { type: "heading", kind: "element", palette: "build", label: L("عنوان", "Heading"), icon: "plus", ai: true,
    props: { text: t(160, "النص", "Text"), level: e(["h1", "h2", "h3", "h4"], "المستوى", "Level") },
    defaults: { text: { ar: "عنوان جديد", en: "New heading" }, level: "h2" } },
  text: { type: "text", kind: "element", palette: "build", label: L("نص", "Text"), icon: "menu", ai: true,
    props: { text: rich(12000, "النص", "Text") }, defaults: { text: { ar: "اكتب هنا…", en: "Write here…" } } },
  image: { type: "image", kind: "element", palette: "build", label: L("صورة", "Image"), icon: "sparkle",
    props: {
      src: img(), alt: t(160, "وصف الصورة", "Alt text"), decorative: b("زخرفية (بدون وصف)", "Decorative"),
      w: n(1, 8000, "العرض الأصلي", "Width (px)"), h: n(1, 8000, "الارتفاع الأصلي", "Height (px)"),
      ratio: e(["auto", "1:1", "4:3", "3:2", "16:9", "3:4", "4:5"], "النسبة", "Aspect ratio"),
      fit: e(["cover", "contain"], "الملاءمة", "Fit"), fx: n(0, 100, "نقطة التركيز أفقيًا", "Focal X"),
      fy: n(0, 100, "نقطة التركيز رأسيًا", "Focal Y"), link: link(), caption: t(160, "تعليق", "Caption"),
      own: b("صورة من العيادة نفسها بس (مش صورة جاهزة)", "The clinic's own photo only (no stock)"),
      // Spec 026: an empty slot shows an art plate (never a cartoon); stock photos keep their attribution.
      stock: stock(), plate: e(PLATES, "الرسمة لو مفيش صورة", "Art plate when empty"), letter: t(2, "حرف الرسمة", "Plate letter"),
      // Fix round (library S5): «صورة الدكتور» — the first doctor's portrait when there is one, else this slot's own picture.
      source: e(["doctor"], "صورة من بيانات العيادة", "Picture from the clinic's data"),
    }, defaults: { ratio: "auto", fit: "cover" } },
  button: { type: "button", kind: "element", palette: "build", label: L("زرار", "Button"), icon: "arrow", ai: true,
    props: { ...buttonProps, fallback: b("لو مش متاح جرّب غيره", "Fall back to another action") },
    defaults: { label: { ar: "احجز الآن", en: "Book now" }, link: "@book", variant: "primary", size: "md" } },
  buttons: { type: "buttons", kind: "element", palette: "build", label: L("مجموعة أزرار", "Buttons"), icon: "arrow", ai: true,
    props: { items: list(4, buttonProps, "الأزرار", "Buttons"), fallback: b("لو مش متاح جرّب غيره", "Fall back to another action") },
    defaults: { items: [{ label: { ar: "احجز الآن", en: "Book now" }, link: "@book", variant: "primary" }] } },
  video: { type: "video", kind: "element", palette: "build", label: L("فيديو", "Video"), icon: "play", frames: ["youtube", "vimeo"], script: ["ui"],
    props: {
      provider: e(["youtube", "vimeo"], "المصدر", "Provider"), vid: { k: "vid", label: L("رقم الفيديو", "Video id") },
      title: t(120, "عنوان الفيديو", "Title"), poster: img("صورة الغلاف", "Poster"),
      ratio: e(["16:9", "4:3", "1:1", "9:16"], "النسبة", "Aspect ratio"),
    }, defaults: { provider: "youtube", ratio: "16:9" } },
  icon: { type: "icon", kind: "element", palette: "build", label: L("أيقونة", "Icon"), icon: "star", ai: true,
    props: { name: ic("الأيقونة", "Icon"), size: n(16, 128, "الحجم", "Size"), shape: e(["none", "circle", "square"], "الإطار", "Shape"), label: t(60, "وصف للقارئ", "Label (screen readers)") },
    defaults: { name: "star", size: 40, shape: "circle" } },
  divider: { type: "divider", kind: "element", palette: "build", label: L("فاصل", "Divider"), icon: "menu", ai: true,
    props: { thickness: n(1, 8, "السُمك", "Thickness"), line: e(["solid", "dashed", "dotted"], "النوع", "Line"), width: n(10, 100, "العرض %", "Width %") },
    defaults: { thickness: 1, line: "solid", width: 100 } },
  spacer: { type: "spacer", kind: "element", palette: "build", label: L("مسافة", "Spacer"), icon: "plus", ai: true,
    props: { size: n(4, 400, "الارتفاع", "Height") }, defaults: { size: 32 } },
  list: { type: "list", kind: "element", palette: "build", label: L("قائمة", "List"), icon: "check", ai: true,
    props: { items: list(30, { text: t(200, "البند", "Item") }, "البنود", "Items"), icon: ic(), ordered: b("مرقّمة", "Numbered"),
      promises: b("وعود العيادة (من بيانات الثقة)", "The clinic's promises (trust data)"), equipment: b("أجهزة العيادة (من بيانات الثقة)", "The clinic's equipment (trust data)"), limit: n(1, 12, "أقصى عدد", "At most") },
    defaults: { icon: "check", items: [{ text: { ar: "بند", en: "Item" } }] } },
  // Spec 026 gaps (library NEEDS): steps of a visit or a treatment — a number, a bold title, a muted line, an optional
  // duration. Vertical (a timeline) or horizontal (side by side on desktop, stacked on phone).
  steps: { type: "steps", kind: "element", palette: "build", label: L("خطوات", "Steps"), icon: "list", ai: true,
    props: { items: list(8, { title: t(80, "الخطوة", "Step"), text: t(200, "سطر تحتها", "Line under it"), time: t(30, "المدة (اختياري)", "Duration (optional)") }, "الخطوات", "Steps"),
      layout: e(["vertical", "horizontal"], "الاتجاه", "Direction") },
    defaults: { layout: "vertical", items: [{ title: { ar: "الكشف", en: "Check-up" }, text: { ar: "بنفحص ونشرح الحالة.", en: "We examine and explain." } },
      { title: { ar: "الخطة والسعر", en: "Plan and price" }, text: { ar: "خطة مكتوبة وسعر واضح قبل البدء.", en: "A written plan and a clear price first." } },
      { title: { ar: "العلاج والمتابعة", en: "Treatment and follow-up" }, text: { ar: "بنتابع معاك لحد ما تطمّن.", en: "We follow up until you are at ease." } }] } },
  quote: { type: "quote", kind: "element", palette: "build", label: L("اقتباس", "Quote"), icon: "quote", ai: true,
    props: { text: t(600, "النص", "Text", true), cite: t(80, "القائل", "Cite") }, defaults: {} },
  counter: { type: "counter", kind: "element", palette: "build", label: L("رقم / إحصائية", "Counter"), icon: "award", script: ["ui"], ai: true,
    props: { value: n(0, 1_000_000_000, "الرقم", "Value"), prefix: t(8, "قبل الرقم", "Prefix"), suffix: t(12, "بعد الرقم", "Suffix"), label: t(80, "الوصف", "Label"), animate: b("عدّ متحرك", "Count up") },
    defaults: { value: 10, suffix: { ar: "+", en: "+" }, animate: true } },
  countdown: { type: "countdown", kind: "element", palette: "build", label: L("عدّ تنازلي", "Countdown"), icon: "clock", script: ["ui"], ai: true,
    props: { until: { k: "datetime", label: L("ينتهي في", "Ends at") }, label: t(80, "الوصف", "Label"), ended: t(120, "بعد الانتهاء", "When ended") },
    defaults: {} },
  map: { type: "map", kind: "element", palette: "build", label: L("خريطة", "Map"), icon: "map", frames: ["gmaps"], script: ["ui"],
    props: { query: t(200, "العنوان أو المكان", "Address or place"), branch: { k: "ref", of: "branches", label: L("فرع", "Branch") }, zoom: n(3, 20, "التقريب", "Zoom"), height: n(200, 800, "الارتفاع", "Height") },
    defaults: { zoom: 15, height: 360 } },
  social: { type: "social", kind: "element", palette: "build", label: L("روابط السوشيال", "Social links"), icon: "globe",
    props: { items: list(8, { network: e(SOCIAL, "الشبكة", "Network"), url: link("الرابط", "URL") }, "الحسابات", "Accounts"), shape: e(["circle", "square", "plain"], "الشكل", "Shape") },
    defaults: { items: [], shape: "circle" } },
  accordion: { type: "accordion", kind: "element", palette: "build", label: L("أكورديون", "Accordion"), icon: "plus", ai: true,
    props: { items: list(20, { title: t(160, "العنوان", "Title"), body: rich(4000, "المحتوى", "Content") }, "البنود", "Items"), first_open: b("أول بند مفتوح", "First open") },
    defaults: { first_open: true, items: [{ title: { ar: "سؤال أو عنوان", en: "A question or a title" }, body: { ar: "اكتب الإجابة هنا.", en: "Write the answer here." } },
      { title: { ar: "سؤال تاني", en: "Another question" }, body: { ar: "اكتب الإجابة هنا.", en: "Write the answer here." } }] } },
  tabs: { type: "tabs", kind: "element", palette: "build", label: L("تبويبات", "Tabs"), icon: "menu", script: ["ui"], ai: true,
    props: { items: list(8, { label: t(40, "اسم التبويب", "Tab"), body: rich(4000, "المحتوى", "Content") }, "التبويبات", "Tabs") },
    defaults: { items: [{ label: { ar: "التبويب الأول", en: "First tab" }, body: { ar: "اكتب المحتوى هنا.", en: "Write the content here." } },
      { label: { ar: "التبويب التاني", en: "Second tab" }, body: { ar: "اكتب المحتوى هنا.", en: "Write the content here." } }] } },
  card: { type: "card", kind: "element", palette: "build", label: L("كارت صورة ونص", "Image + text card"), icon: "card", ai: true,
    props: { image: img(), stock: stock(), alt: t(160, "وصف الصورة", "Alt text"), icon: ic(), title: t(120, "العنوان", "Title"), text: rich(600, "النص", "Text"), link: link(), cta: t(30, "نص الرابط", "Link label") },
    defaults: { title: { ar: "عنوان", en: "Title" } } },
  logos: { type: "logos", kind: "element", palette: "build", label: L("شريط شعارات", "Logo strip"), icon: "award",
    props: { items: list(16, { src: img("الشعار", "Logo"), alt: t(80, "الاسم", "Name"), link: link() }, "الشعارات", "Logos"), gray: b("رمادي", "Greyscale") },
    defaults: { items: [] } },
  badge: { type: "badge", kind: "element", palette: "build", label: L("شارة", "Badge"), icon: "star", ai: true,
    props: { text: t(60, "النص", "Text"), icon: ic(), tone: e(["primary", "accent", "soft", "dark", "light", "success"], "اللون", "Tone") },
    defaults: { text: { ar: "جديد", en: "New" }, tone: "soft" } },
  menu: { type: "menu", kind: "element", palette: "build", label: L("روابط / قائمة", "Menu links"), icon: "menu",
    props: { items: list(10, { label: t(40, "النص", "Label"), link: link() }, "الروابط", "Links"), layout: e(["row", "column"], "الاتجاه", "Direction") },
    defaults: { items: [], layout: "row" } },

  // Spec 030 (builder freedom): any https page in a sandboxed frame — a Google Form, Calendly, an Instagram post, a
  // TikTok, a Facebook video, Spotify … (src/embed.ts turns a share link or an <iframe> snippet into the address).
  embed: { type: "embed", kind: "element", palette: "build", label: L("تضمين (فورم، إنستجرام، تيك توك…)", "Embed (form, Instagram, TikTok…)"), icon: "code", ai: false,
    props: {
      url: { k: "embed", label: L("الرابط أو كود التضمين", "Link or embed code") }, title: t(120, "عنوان للقارئ", "Title (accessibility)"),
      size: e(["16:9", "4:3", "1:1", "9:16", "sm", "md", "lg", "xl"], "المقاس", "Size"),
    }, defaults: { size: "md" } },
  // Spec 030: a plain table (price lists, schedules, comparisons). Up to 6 columns; the first row may be the header.
  table: { type: "table", kind: "element", palette: "build", label: L("جدول", "Table"), icon: "grid", ai: true,
    props: {
      cols: n(1, 6, "عدد الأعمدة", "Columns"), header: b("أول صف عناوين", "First row is the header"), striped: b("صفوف متبادلة اللون", "Striped rows"),
      first: b("أول عمود بخط تقيل", "Bold first column"), caption: t(120, "عنوان الجدول", "Caption"),
      rows: list(40, { c1: t(200, "1", "1"), c2: t(200, "2", "2"), c3: t(200, "3", "3"), c4: t(200, "4", "4"), c5: t(200, "5", "5"), c6: t(200, "6", "6") }, "الصفوف", "Rows"),
    }, defaults: { cols: 3, header: true, rows: [
      { c1: { ar: "الخدمة", en: "Service" }, c2: { ar: "المدة", en: "Duration" }, c3: { ar: "السعر", en: "Price" } },
      { c1: { ar: "اكتب هنا", en: "Write here" }, c2: { ar: "—", en: "—" }, c3: { ar: "—", en: "—" } },
      { c1: { ar: "اكتب هنا", en: "Write here" }, c2: { ar: "—", en: "—" }, c3: { ar: "—", en: "—" } }] } },

  // Spec 026: the label over a heading (a rule, a section number «01 — الخدمات», caps or a sticker, by theme) and a small
  // floating card (next free slot, a rating, a fact) that may overlap a picture's corner.
  eyebrow: { type: "eyebrow", kind: "element", palette: "build", label: L("عنوان صغير فوق العنوان", "Eyebrow"), icon: "menu", ai: true,
    props: { text: t(60, "النص", "Text"), number: n(0, 99, "رقم السكشن", "Section number"), tag: t(20, "ستيكر العرض قبله (مثلا «عرض ديسمبر»)", "Offer tag before it (e.g. «December offer»)") }, defaults: { text: { ar: "عنوان صغير", en: "Eyebrow" } } },
  callout: { type: "callout", kind: "element", palette: "build", label: L("كارت صغير عائم", "Floating card"), icon: "card", ai: true,
    props: {
      label: t(40, "العنوان الصغير", "Label"), value: t(60, "القيمة", "Value"), sub: t(60, "سطر تحتها", "Line under"),
      dot: b("نقطة خضرا (متاح)", "Green dot"), stars: b("نجوم", "Stars"),
      live: e(["next"], "قيمة حية من الحجز", "Live value from booking"),
    }, defaults: { label: { ar: "أقرب ميعاد متاح", en: "Next free slot" }, value: { ar: "احجز في دقيقة", en: "Book in a minute" }, dot: true } },

  // ---------------------------------------------------------------- clinic widgets ("ويدجتس العيادة")
  services: v1("services", L("الخدمات والأسعار", "Services & prices"), "check", { reads: ["services"] }, {
    variant: e(["list_ruled", "bento", "photo_cards", "chips", "tabs"], "الشكل", "Design"),
    feature: { k: "ref", of: "services", label: L("الخدمة المميزة", "Feature service") },
    installments: t(80, "سطر التقسيط", "Instalments line"), limit: n(1, 40, "أقصى عدد", "Show at most"),
    icons: b("أيقونة لكل خدمة", "An icon per service"),
  }),
  doctors: v1("doctors", L("الأطباء", "Doctors"), "user", { reads: ["doctors"] }, {
    variant: e(["grid", "row", "spotlight", "carousel"], "الشكل", "Design"),
    photos: list(30, { doctor: { k: "ref", of: "doctors", label: L("الطبيب", "Doctor") }, src: img("الصورة", "Photo"), cred: t(120, "المؤهلات", "Credentials") }, "صور ومؤهلات الأطباء", "Doctors' photos and credentials"),
    quote: t(400, "اقتباس (للعرض المميز)", "Quote (spotlight)", true), signature: t(40, "التوقيع بالإنجليزي", "Signature (Latin)"),
    creds: list(8, { text: t(120, "المؤهل", "Credential") }, "قائمة المؤهلات", "Credentials list"), button: b("زرار حجز", "Book button"),
  }),
  doctor: { type: "doctor", kind: "widget", palette: "clinic", label: L("كارت طبيب", "Doctor card"), icon: "stethoscope", reads: ["doctors"],
    props: { doctor: { k: "ref", of: "doctors", label: L("الطبيب", "Doctor") }, button: b("زرار حجز", "Book button") }, defaults: { button: true } },
  specialties: { type: "specialties", kind: "widget", palette: "clinic", label: L("التخصصات", "Specialties"), icon: "heart", reads: ["services", "doctors"], ai: true,
    props: { title: t(80, "العنوان", "Title"), intro: t(200, "مقدمة", "Intro", true) }, defaults: {} },
  hours: v1("hours", L("المواعيد والفروع", "Opening hours"), "clock", { reads: ["branches"] }),
  branches: { type: "branches", kind: "widget", palette: "clinic", label: L("الفروع والخريطة", "Branches + map"), icon: "pin", reads: ["branches"], frames: ["gmaps"], script: ["ui"], ai: true,
    props: { title: t(80, "العنوان", "Title"), map: b("خريطة لكل فرع", "Map per branch") }, defaults: { map: true } },
  stats: { type: "stats", kind: "widget", palette: "clinic", label: L("أرقام العيادة", "Clinic numbers"), icon: "award", reads: ["doctors", "services", "branches"], script: ["ui"], ai: true,
    props: { logo: b("شعار العيادة فوق الأرقام", "Clinic logo above"), card: b("داخل كارت", "In a card"), items: list(6, { kind: e(["doctors", "services", "branches", "specialties", "rating", "years", "cases", "custom"], "الرقم", "Number"), value: n(0, 1_000_000_000, "قيمة (للمخصص)", "Value (custom)"), text: t(12, "قيمة كنص (مثلا 4.9)", "Value as text (e.g. 4.9)"), stars: b("نجوم", "Stars"), label: t(60, "الوصف", "Label"), suffix: t(8, "بعد الرقم", "Suffix") }, "الأرقام", "Numbers"), animate: b("عدّ متحرك", "Count up"),
      variant: e(["proof", "band", "cards"], "الشكل", "Design"), trust: b("بيانات الثقة الأول (تقييم، سنين، حالات)", "Trust data first (rating, years, cases)") },
    defaults: { items: [{ kind: "doctors" }, { kind: "services" }], animate: true } },
  booking: v1("booking", L("الحجز أونلاين", "Online booking"), "calendar", { reads: ["doctors"], script: ["form", "booking"] }, {
    variant: e(["card", "wide"], "الشكل", "Design"), fee: t(80, "سطر الرسوم", "Fee line"),
  }),
  form: v1("form", L("فورم طلب موعد", "Request form"), "mail", { reads: ["doctors", "services"], script: ["form"] }, {
    variant: e(["card", "short_lead", "whatsapp_handoff"], "الشكل", "Design"),
  }),
  whatsapp: v1("whatsapp", L("زرار واتساب", "WhatsApp button"), "whatsapp"),
  call: { type: "call", kind: "widget", palette: "clinic", label: L("زرار اتصال", "Call button"), icon: "phone", ai: true,
    props: { label: t(30, "النص", "Label"), variant: e(BUTTON_VARIANTS, "الشكل", "Style"), number: b("اظهار الرقم", "Show the number") }, defaults: { number: true } },
  contact: v1("contact", L("اتصال واتجاهات", "Call & directions"), "map"),
  testimonials: v1("testimonials", L("آراء المرضى", "Testimonials"), "quote", { consent: true, ai: false }, {
    variant: e(["google_strip", "quote_large", "single", "cards"], "الشكل", "Design"),
    rating: { k: "plain", max: 4, pattern: "^[0-5](\\.[0-9])?$", label: L("التقييم (مثلا 4.9)", "Rating (e.g. 4.9)") }, count: t(30, "عدد التقييمات", "Number of reviews"),
  }),
  before_after: v1("before_after", L("قبل وبعد", "Before / after"), "sparkle", { consent: true, ai: false }, {
    variant: e(["pairs", "slider"], "الشكل", "Design"),
  }),
  faq: v1("faq", L("أسئلة شائعة", "FAQ"), "info", {}, {
    variant: e(["split", "plain"], "الشكل", "Design"), aside: t(120, "سطر جنب العنوان", "Aside line"),
  }),
  offer: v1("offer", L("عرض", "Offer"), "star", { script: ["ui"] }, {
    countdown: b("عدّ تنازلي حتى نهاية العرض", "Countdown to the end"),
    variant: e(["card", "band", "hero"], "الشكل", "Design"), service: { k: "ref", of: "services", label: L("سعر من خدمة", "Price from a service") },
    sells: b("السعر من الخدمة اللي الصفحة بتبيعها", "Price from the service this page sells"),
    offer_example: b("أرقام العرض دي مثال (من القالب)", "These offer numbers are an example (from the template)"),
    price: n(1, 10_000_000, "السعر الجديد", "Price"), old_price: n(1, 10_000_000, "السعر القديم", "Old price"),
    sticker: t(12, "الستيكر (مثلا ‎-40%)", "Sticker (e.g. -40%)"), installments: t(80, "سطر التقسيط", "Instalments line"),
    image: img("الصورة", "Picture"), stock: stock(), alt: t(160, "وصف الصورة", "Alt text"), plate: e(PLATES, "الرسمة لو مفيش صورة", "Art plate when empty"),
    example: b("السعر ده مثال (من القالب)", "This price is an example (from the template)"),
  }),
  gallery: v1("gallery", L("معرض صور", "Gallery"), "grid", { ai: false, kind: "element", palette: "build", group: "media" }),
  slideshow: { type: "slideshow", kind: "element", palette: "build", group: "media", label: L("عرض شرائح", "Slideshow"), icon: "slides",
    props: {
      images: list(12, { src: img(), alt: t(120, "وصف الصورة", "Alt text"), caption: t(160, "تعليق", "Caption") }, "الصور", "Pictures"),
      ratio: e(["16:9", "4:3", "3:2", "1:1"], "النسبة", "Aspect ratio"), dots: b("نقاط التنقل", "Dots"),
    }, defaults: { images: [], ratio: "16:9", dots: true } },
  // Custom code (code.ts): HTML / CSS / JS that runs ONLY in a sandboxed frame on the separate code origin. Needs the
  // permission `sites.custom_code` to save, the platform switch on (`sites.settings.custom_code` ≠ off), never from AI.
  code: { type: "code", kind: "element", palette: "build", group: "advanced", label: L("كود مخصص", "Custom code"), icon: "code", frames: ["code"], script: ["ui"], ai: false,
    props: {
      title: t(120, "عنوان للقارئ", "Title (accessibility)"),
      html: { k: "plain", max: 61440, label: L("HTML", "HTML") },
      css: { k: "plain", max: 61440, label: L("CSS", "CSS") },
      js: { k: "plain", max: 61440, label: L("JavaScript", "JavaScript") },
      height: e(["auto", "fixed"], "الارتفاع", "Height"),
      h_desktop: n(40, 4000, "ارتفاع الكمبيوتر", "Desktop height"),
      h_tablet: n(40, 4000, "ارتفاع التابلت", "Tablet height"),
      h_phone: n(40, 4000, "ارتفاع الموبايل", "Phone height"),
    }, defaults: { title: { ar: "محتوى مخصص", en: "Custom content" }, html: "<p>Hello</p>", height: "auto" } },
  logo: { type: "logo", kind: "element", palette: "build", group: "media", label: L("الشعار", "Logo"), icon: "logo", reads: ["clinic"],
    props: { name: b("اسم العيادة بجانبه", "Clinic name next to it"), size: n(24, 200, "الحجم", "Size"), link: b("يفتح الرئيسية", "Links to home") },
    defaults: { name: true, size: 48, link: true } },
  insurance: { type: "insurance", kind: "widget", palette: "clinic", label: L("شركات التأمين", "Insurance / payers"), icon: "shield",
    props: { title: t(80, "العنوان", "Title"), items: list(30, { name: t(80, "الاسم", "Name"), logo: img("الشعار", "Logo"), example: b("مثال (من القالب)", "Example (from the template)") }, "الشركات", "Payers"), variant: e(["grid", "marquee", "inline", "payments"], "الشكل", "Design"),
      label: t(30, "العنوان القصير (مثلا «طرق الدفع»)", "Short label (e.g. «Ways to pay»)"), source: e(["insurers", "accreditations"], "من بيانات الثقة", "From the trust data") }, defaults: { items: [] } },
  qr: { type: "qr", kind: "widget", palette: "clinic", label: L("QR / رابط قصير", "QR / short link"), icon: "card",
    props: { code: { k: "code", label: L("الكود", "Code") }, label: t(80, "الوصف", "Label"), size: n(96, 320, "الحجم", "Size") }, defaults: { size: 160 } },
  lang_switch: { type: "lang_switch", kind: "widget", palette: "clinic", label: L("تبديل اللغة", "Language switch"), icon: "globe", props: {}, defaults: {} },
  header: { type: "header", kind: "widget", palette: "clinic", label: L("الهيدر", "Header block"), icon: "home", reads: ["clinic"],
    props: {
      logo: b("الشعار واسم العيادة", "Logo and name"), menu: e(["auto", "custom", "none"], "القائمة", "Menu"),
      items: list(8, { label: t(40, "النص", "Label"), link: link() }, "روابط القائمة", "Menu links"),
      cta: t(30, "زرار الحجز", "Button label"), cta_link: link("رابط الزرار", "Button link"), call: b("زرار اتصال", "Call button"), langs: b("تبديل اللغة", "Language switch"),
      variant: e(["bar", "overlay", "centered"], "الشكل", "Design"), util: b("شريط معلومات فوق الهيدر", "Utility bar"), sub: t(40, "اسم فرعي بالإنجليزي", "Latin sub-name"),
      whatsapp: b("زرار واتساب", "WhatsApp button"),
      short_name: t(24, "اسم مختصر للموبايل", "Short name on phones"),
    }, defaults: { logo: true, menu: "auto", call: true, langs: true } },
  footer: v1("footer", L("الفوتر", "Footer block"), "home", {}, {
    links: list(8, { label: t(40, "النص", "Label"), link: link() }, "روابط", "Links"),
    social: list(8, { network: e(SOCIAL, "الشبكة", "Network"), url: link("الرابط", "URL") }, "السوشيال", "Social"),
    hours: b("المواعيد", "Opening hours"),
    variant: e(["dark", "sunken"], "الشكل", "Design"),
  }),
};

// Tile groups (spec 025 UI direction): every element and widget sits in one group of its palette.
const GROUP_OF: Record<string, Group> = {
  heading: "basic", text: "basic", image: "basic", button: "basic", buttons: "basic", list: "basic", steps: "basic", quote: "basic", badge: "basic", icon: "basic",
  eyebrow: "basic", callout: "interactive",
  divider: "structure", spacer: "structure", menu: "structure",
  video: "media", logos: "media", map: "media",
  accordion: "interactive", tabs: "interactive", table: "interactive", embed: "media", countdown: "interactive", counter: "interactive", card: "interactive", social: "interactive",
  services: "clinic", doctors: "clinic", doctor: "clinic", specialties: "clinic", hours: "clinic", branches: "clinic", stats: "clinic", insurance: "clinic",
  booking: "actions", form: "actions", whatsapp: "actions", call: "actions", contact: "actions", qr: "actions", offer: "actions",
  testimonials: "trust", before_after: "trust", faq: "trust",
  header: "site", footer: "site", lang_switch: "site",
};
for (const d of Object.values(NODES)) if (GROUP_OF[d.type]) d.group = GROUP_OF[d.type];

/** Element / widget types (what a column may hold). */
export const ITEM_TYPES = Object.values(NODES).filter((d) => d.kind === "element" || d.kind === "widget").map((d) => d.type);
export const ELEMENT_TYPES = Object.values(NODES).filter((d) => d.kind === "element").map((d) => d.type);
export const WIDGET_TYPES = Object.values(NODES).filter((d) => d.kind === "widget").map((d) => d.type);
/** Types the AI may write. */
export const AI_NODE_TYPES = Object.values(NODES).filter((d) => d.ai).map((d) => d.type);
/** Widgets with per-item consent (SEC-022): the consent check walks the tree for these. */
export const CONSENT_NODE_TYPES = Object.values(NODES).filter((d) => d.consent).map((d) => d.type);

/** Fonts (FR-v2-THEME): system stacks plus self-hosted families (served from `/_fonts/`, no third party). */
export const WEB_FONTS: Record<string, { family: string; label: string; files: { w: number; subset: "arabic" | "latin"; file: string }[] }> = {
  cairo: { family: "Cairo", label: "Cairo", files: fontFiles("cairo") },
  tajawal: { family: "Tajawal", label: "Tajawal", files: fontFiles("tajawal") },
  plex: { family: "IBM Plex Sans Arabic", label: "IBM Plex Sans Arabic", files: fontFiles("ibm-plex-sans-arabic") },
  almarai: { family: "Almarai", label: "Almarai", files: fontFiles("almarai") },
};
function fontFiles(name: string) {
  return [400, 700].flatMap((w) => (["arabic", "latin"] as const).map((subset) => ({ w, subset, file: `${name}-${subset}-${w}-normal.woff2` })));
}
export const FONT_KEYS = ["sans", "serif", "rounded", ...Object.keys(WEB_FONTS)];
export const BUTTON_STYLES = ["solid", "soft", "outline"] as const;

/** Theme keys of a v2 site (`sites.theme`): v1 keys + design tokens changed in one place. */
export const THEME_V2_KEYS = ["palette", "font", "corners", "style", "colors", "swatches", "font_heading", "buttons", "pack", "numerals"] as const;
/** The clinic's brand tokens (`theme.colors`, `#rrggbb`); `palette` stays the preset they started from. */
export const THEME_COLOR_KEYS = ["primary", "accent", "text", "muted", "bg", "surface", "soft", "success", "danger"] as const;
export const MAX_SWATCHES = 6;

/** The tiles of one palette, by group, in catalogue order (the editor renders exactly this). */
export function paletteOf(p: Palette): { group: (typeof GROUPS)[number]; tiles: NodeDef[] }[] {
  return GROUPS.filter((g) => g.palette === p)
    .map((group) => ({ group, tiles: Object.values(NODES).filter((d) => d.palette === p && d.group === group.key && d.type !== "column") }))
    .filter((x) => x.tiles.length);
}

/**
 * The node a tile inserts on drop, with fresh ids from `id()`: an element / widget alone (the editor puts it in the
 * target column), a row with its empty columns, or a section with one row and one column holding nothing yet.
 */
export function newNode(type: string, id: () => string, layout = "1"): Node {
  const d = NODES[type];
  if (!d) throw new Error("unknown_type");
  const props = structuredClone(d.defaults);
  if (type === "row") {
    const cols = (LAYOUTS[layout] ?? [1]).map(() => ({ id: id(), type: "column", children: [] as Node[] }));
    return { id: id(), type: "row", props: { layout: LAYOUTS[layout] ? layout : "1" }, children: cols };
  }
  if (type === "column") return { id: id(), type: "column", children: [] };
  if (type === "section") return { id: id(), type: "section", props, children: [newNode("row", id, layout)] };
  return Object.keys(props).length ? { id: id(), type, props } : { id: id(), type };
}
