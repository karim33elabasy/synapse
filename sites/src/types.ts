import type { Stock } from "./stock.ts";
// Shared types of the sites module (spec 024, contracts/section-schema.md).
// Pure data: no DOM, no Node or Worker APIs.

/** Text by language code, e.g. `{"ar": "…", "en": "…"}`. */
export type I18n = Record<string, string>;

export type Breakpoint = "desktop" | "tablet" | "mobile";

export interface BreakpointSettings {
  hidden?: boolean;
  space?: "s" | "m" | "l";
  text?: "s" | "m" | "l";
  cols?: 1 | 2 | 3 | 4;
  align?: "start" | "center";
}

export interface Section {
  id: string;
  type: string;
  version: number;
  content: Record<string, unknown>;
  settings?: Partial<Record<Breakpoint, BreakpointSettings>>;
}

export interface PageDraft {
  v: 1;
  sections: Section[];
}

/** A page draft of either schema: v1 (`{v: 1, sections}`) or builder v2 (`{schema: 2, …}`, catalog.ts). */
export type AnyDraft = PageDraft | import("./catalog.ts").PageDraftV2;

export type PageKind = "home" | "page" | "landing";

export interface Page {
  /** `''` for the home page. */
  slug: string;
  kind: PageKind;
  title: I18n;
  draft: PageDraft | import("./catalog.ts").PageDraftV2;
}

export interface Theme {
  palette?: string;
  font?: string;
  corners?: string;
  /** Layout family of the template (`classic`, `bold`, `landing`). */
  style?: string;
  /** v2 design tokens (spec 025): colours `#rrggbb` (primary, accent, text, bg, surface, soft). */
  colors?: Record<string, string>;
  /** v2: heading font key (catalog FONT_KEYS); `font` is the body font. */
  font_heading?: string;
  /** v2: button style `solid` | `soft` | `outline`. */
  buttons?: string;
  /** Spec 026: the design-language theme (`atelier` | `clinical` | `warm` | `bold` | `noir`); absent = mapped from `style`. */
  pack?: string;
  /** Spec 026: numerals of the site, `latn` (300, default) or `arab` (٣٠٠). */
  numerals?: string;
}

export interface SiteSettings {
  show_prices?: boolean;
  /** E.164, e.g. `+201001234567`. */
  whatsapp?: string | null;
  phone?: string | null;
  /** Platform kill switch of custom code (spec 025): `off` hides every custom code element. Default on. */
  custom_code?: "on" | "off";
  /** Fix round: the clinic's short name for the phone header (≤ 24 characters). */
  short_name?: string;
  /** Fix round: the clinic's vertical (honesty.ts VERTICALS); absent = inferred from its specialties. */
  vertical?: string;
}

/** The site row as the renderer needs it (from `site_publish_begin`). */
export interface Site {
  subdomain: string;
  default_lang: string;
  extra_langs: string[];
  theme?: Theme;
  settings?: SiteSettings;
}

export interface Hours {
  /** 0 = Sunday … 6 = Saturday. */
  day: number;
  /** `HH:MM`, 24 h. */
  open: string;
  close: string;
}

export interface Branch {
  id: string;
  name: I18n;
  address?: I18n | null;
  phone?: string | null;
  /** https link to a map (optional; else built from the address). */
  map_url?: string | null;
  hours?: Hours[];
}

export interface Doctor {
  id: string;
  name: I18n;
  title?: I18n | null;
  specialty?: I18n | null;
  // Spec 026 gaps: the doctor's website profile (`site_doctor_profiles`), all optional.
  /** Portrait from the picture library (`/media/<file>`), else a hotlinked starter photo (`stock`, src/stock.ts). */
  photo?: string | null;
  stock?: Stock | null;
  /** Focal point of the portrait, 0–100. */
  fx?: number;
  fy?: number;
  /** Credentials lines (degree, university, fellowships), one I18n per line. */
  creds?: I18n[];
  /** Languages the doctor speaks, as the owner wrote them. */
  langs?: string[];
  /** Short bio. */
  bio?: I18n | null;
  featured?: boolean;
  /** Practising since (year). */
  since?: number | null;
}

/** Spec 026 gaps: clinic-level proof entered by the owner (`sites.proof`); widgets hide every empty part. */
export interface Proof {
  /** Rating with its source («Google»); never invented. */
  rating?: { value: number; count?: number; source: string; url?: string } | null;
  /** Founding year (years since are computed at render). */
  founded?: number | null;
  /** Treated cases, owner-entered. */
  cases?: { value: number; label?: I18n } | null;
  accreditations?: { name: I18n; logo?: string | null }[];
  insurers?: { name: string; logo?: string | null }[];
  /** Fix round: the ways to pay the owner ticked («valU», «InstaPay», «فيزا», «كاش»…); empty = none shown. */
  payments?: string[];
  /** Fix round: the clinic offers instalments (the owner said so); unlocks «تقسيط» lines and chips. */
  instalments?: boolean;
  /** Fix round 2: «وعود العيادة» — the standard promises the owner switched on (honesty.ts PROMISES keys). */
  promises?: string[];
  /** Fix round 2: the owner's own promise lines (up to 6). */
  promises_custom?: I18n[];
  /** Branch id → its photo (a library picture or a starter photo) and focal point. */
  branch_photos?: Record<string, { src?: string | null; stock?: Stock | null; fx?: number; fy?: number }>;
}

export interface Service {
  id: string;
  name: I18n;
  specialty?: I18n | null;
  /** Shown only when `show_prices` is on. */
  price?: number | null;
}

/**
 * The clinic data snapshot (`_site_data(org)`): public clinic data only, rows
 * with `shown_online = false` already left out by SQL. Never patient data.
 */
export interface SiteData {
  clinic: {
    name: I18n;
    /** Same-origin path (`/media/…`) or a `data:image/…;base64,` URI; anything else is ignored. */
    logo_url?: string | null;
    brand?: { primary?: string | null; accent?: string | null } | null;
  };
  /** Clinic phone / WhatsApp (E.164); fall back to `site.settings`. */
  phone?: string | null;
  whatsapp?: string | null;
  show_prices?: boolean;
  /** ISO 4217, e.g. `EGP`. */
  currency?: string | null;
  branches: Branch[];
  doctors: Doctor[];
  services: Service[];
  /** Spec 026 gaps: the owner's proof data (absent = none). */
  proof?: Proof | null;
}

export interface Language {
  code: string;
  dir: "rtl" | "ltr";
  /** Own name, for the switcher. */
  name: string;
}

export interface RenderOptions {
  /** Spec 030: free embeds as a labelled card instead of a live frame (the editor's own preview: its CSP loads no other site). */
  embedCards?: boolean;
  /** Rows of `site_languages`; defaults to ar + en. */
  languages?: Language[];
  /** Public origin, default `https://<subdomain>.<rootDomain>`. */
  origin?: string;
  rootDomain?: string;
  /** Fixed WhatsApp code per page slug (`SP-XXXXXX`). */
  pageCodes?: Record<string, string>;
  /** Preview: `noindex`, form disabled. */
  preview?: boolean;
  /** Where "Report this page" points. */
  reportUrl?: string;
  /** Minimum seconds before a form may be sent (platform setting). */
  minSeconds?: number;
  /** US6: the clinic's Meta Pixel in force (`site_publish_extras`); ignored in a preview. */
  pixel?: { meta: string; event?: string } | null;
  /** US6 A / B: variant B slug → page A slug. */
  variants?: Record<string, string>;
  /** Spec 025 custom code: absolute URL prefix of this render's code files on the code origin, e.g.
   * `https://elmagd--code.bondxtech.com/7/` (publish) or `…/_preview/<token>/` (preview). */
  codeBase?: string;
  /** Editor canvas (spec 025 Phase B): every node carries `.i-<id>`, empty nodes keep a placeholder, custom code is not
   * framed. Never set for a publish or a preview link. */
  editor?: boolean;
  /** Fix round (honesty.ts): how template examples render — `hide` (default for a publish), `badge` (default in the
   * editor and a preview), `plain` (thumbnails: shown without a badge). */
  examples?: "hide" | "badge" | "plain";
  /** Spec 025 T303: picture sizes (`site_publish_extras.media`): file → its width, height and variant widths. */
  media?: MediaSizes;
}

/** `<file>` → `{w, h, v: [480, 960, 1600]}` (the variant widths that exist in R2). */
export type MediaSizes = Record<string, { w: number; h: number; v: number[] }>;

export interface OutputFile {
  path: string;
  type: string;
  body: string;
  /** HTML pages: allow-listed frame keys the page uses (`youtube`, `vimeo`, `gmaps`, `code`); the Worker adds their
   * hosts to the page's Content-Security-Policy header (stored as R2 metadata `frames`). */
  frames?: string[];
}

export interface SchemaError {
  path: string;
  code: string;
}

export interface ValidationResult {
  ok: boolean;
  errors: SchemaError[];
}
