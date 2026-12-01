// Section library v1 and `validateSite` (contracts/section-schema.md, FR-003).
// The Worker refuses to render anything that fails this check.

import type { Language, SchemaError, ValidationResult } from "./types.ts";
import { DEFAULT_LANGUAGES, CONSENTS } from "./i18n.ts";
import { CORNERS, FONTS, PALETTES, STYLES } from "./theme.ts";

export const SCHEMA_VERSION = 1;
export const MAX_PAGES = 20;
export const MAX_SECTIONS = 30;

export type Field =
  | { k: "text"; max: number; multiline?: boolean }
  | { k: "bool" }
  | { k: "enum"; values: readonly string[] }
  | { k: "items"; max: number }
  | { k: "date" }
  | { k: "consent" }
  /** A media path of this site (`/media/<32 hex>.<webp|jpg|png>`), uploaded through the editor (R2 `media/<site>/…`). */
  | { k: "image" }
  /** A first name or initials (testimonials): short, no digits, no "@" (never a phone, a file number or an email). */
  | { k: "person"; max: number }
  /** Id of a recorded consent of this site (`site_consents`, a UUID); checked against the records when publishing. */
  | { k: "consent_ref" }
  | { k: "list"; max: number; of: Record<string, Field> };

const text = (max: number, multiline = false): Field => ({ k: "text", max, multiline });
const bool: Field = { k: "bool" };
const items = (max: number): Field => ({ k: "items", max });
const image: Field = { k: "image" };

export interface SectionSpec {
  version: number;
  fields: Record<string, Field>;
}

/** The fixed, versioned section library (phase 1). */
export const LIBRARY: Record<string, SectionSpec> = {
  hero: {
    version: 1,
    fields: {
      title: text(80),
      subtitle: text(200, true),
      button: { k: "enum", values: ["form", "whatsapp", "call"] },
      button_label: text(30),
      image,
    },
  },
  text: { version: 1, fields: { title: text(80), body: text(1200, true) } },
  services: {
    version: 1,
    fields: { title: text(80), intro: text(200, true), items: items(60), group_by_specialty: bool },
  },
  doctors: { version: 1, fields: { title: text(80), intro: text(200, true), items: items(60) } },
  hours: { version: 1, fields: { title: text(80), show_map_link: bool } },
  offer: {
    version: 1,
    fields: { title: text(80), body: text(300, true), note: text(120), until: { k: "date" } },
  },
  faq: {
    version: 1,
    fields: {
      title: text(80),
      items: { k: "list", max: 12, of: { question: text(120), answer: text(600, true) } },
    },
  },
  form: {
    version: 1,
    fields: {
      title: text(80),
      intro: text(200, true),
      ask_doctor: bool,
      ask_service: bool,
      ask_day: bool,
      button: text(30),
      consent: { k: "consent" },
    },
  },
  whatsapp: { version: 1, fields: { title: text(80), label: text(30), text: text(160) } },
  contact: { version: 1, fields: { title: text(80), call: bool, directions: bool } },
  footer: { version: 1, fields: { text: text(160, true) } },
  // Phase 2 (T040): pictures of the place and the work. No faces of patients: testimonials and before / after
  // (which need a recorded consent) are separate types, not this one.
  gallery: {
    version: 1,
    fields: {
      title: text(80),
      intro: text(200, true),
      images: { k: "list", max: 12, of: { src: image, alt: text(120) } },
    },
  },
  // Phase 3 (US9, T060): online booking with the request form inside as its fallback. `items` limits the doctors
  // offered ("all" or ids); what each doctor offers and when comes from the server, never from the page.
  booking: {
    version: 1,
    fields: { title: text(80), intro: text(200, true), items: items(60), button: text(30), consent: { k: "consent" } },
  },
  // Phase 2 (T040): what patients said. Text and a first name or initials only; an item is published only when the
  // owner ticked that the person agreed (`consented`); the publish check names any item without it.
  testimonials: {
    version: 1,
    fields: {
      title: text(80),
      intro: text(200, true),
      items: { k: "list", max: 12, of: { text: text(300, true), name: { k: "person", max: 20 }, consented: bool } },
    },
  },
  // Phase 2 (T040): before / after pictures. Each pair needs a recorded consent (`site_consents`, kind before_after:
  // who recorded it, when, what it covers); the page shows the two pictures and the caption only, never the consent.
  before_after: {
    version: 1,
    fields: {
      title: text(80),
      intro: text(200, true),
      pairs: { k: "list", max: 8, of: { before: image, after: image, caption: text(120), consent: { k: "consent_ref" } } },
    },
  },
};

/** Sections that show people and need consent per item before publishing (SEC-022). */
export const CONSENT_TYPES = ["testimonials", "before_after"] as const;

/** Path of an image uploaded to the site's media (`/media/<32 hex>.<ext>`). */
export const MEDIA_PATH = /^\/media\/[0-9a-f]{32}\.(webp|jpg|png)$/;
/** Slugs a page may not take (Worker routes, asset folders); language codes are refused as well. */
export const RESERVED_SLUGS_LIST = ["assets", "media", "q", "_api", "_admin", "_preview", "_editor", "404", "robots.txt", "sitemap.xml"];

const SECTION_ID = /^[a-z0-9]{1,12}$/;
const ITEM_ID = /^[A-Za-z0-9_-]{1,64}$/;
const SLUG = /^[a-z0-9-]{1,40}$/;
const SUBDOMAIN = /^[a-z0-9]([a-z0-9-]{1,38})[a-z0-9]$/;
const DATE = /^\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])$/;
const LANG = /^[a-z]{2,3}(-[A-Z]{2})?$/;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
/** A person's label may not look like a phone, an id or an email. */
const PERSON_BAD = /[0-9@٠-٩۰-۹]/;
/** Slugs that would hide a Worker route or an asset folder. */
const RESERVED_SLUGS = new Set(RESERVED_SLUGS_LIST);
// Control characters refused in text (tab and newline allowed only in multiline fields).
const CTRL_ANY = /[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F-\u009F‪-‮⁦-⁩]/;
const BREAKPOINTS = ["desktop", "tablet", "mobile"];
const SETTING_KEYS: Record<string, (v: unknown) => boolean> = {
  hidden: (v) => typeof v === "boolean",
  space: (v) => v === "s" || v === "m" || v === "l",
  text: (v) => v === "s" || v === "m" || v === "l",
  cols: (v) => v === 1 || v === 2 || v === 3 || v === 4,
  align: (v) => v === "start" || v === "center",
};
/** What the renderer reads of the site row and of a page row. Other row columns (`id`, `state`,
 * `position`, … as `site_publish_begin` sends them) are not content: they are ignored, never refused. */
export const SITE_KEYS = ["subdomain", "default_lang", "extra_langs", "theme", "settings"] as const;
export const PAGE_KEYS = ["slug", "kind", "title", "draft"] as const;
const SECTION_KEYS = ["id", "type", "version", "content", "settings"];
const THEME_KEYS: Record<string, readonly string[]> = {
  palette: Object.keys(PALETTES),
  font: Object.keys(FONTS),
  corners: Object.keys(CORNERS),
  style: STYLES,
};

function isObj(v: unknown): v is Record<string, unknown> {
  return typeof v === "object" && v !== null && !Array.isArray(v);
}

function unknownKeys(o: Record<string, unknown>, allowed: readonly string[], path: string, errs: SchemaError[]) {
  for (const k of Object.keys(o)) if (!allowed.includes(k)) errs.push({ path: `${path}.${k}`, code: "unknown_field" });
}

function cpLength(s: string): number {
  let n = 0;
  for (const _ of s) n++;
  return n;
}

// Text maps may hold any language (a template carries ar and en even for an Arabic-only
// site, and the Worker passes only the site's own languages): texts of a well-formed language
// code the site does not publish are never rendered, so they are ignored, not refused.
// Only a malformed key is an error.
function checkI18n(v: unknown, f: { max: number; multiline?: boolean }, langs: string[], path: string, errs: SchemaError[]) {
  if (!isObj(v)) return errs.push({ path, code: "not_text_map" });
  for (const [lang, s] of Object.entries(v)) {
    const p = `${path}.${lang}`;
    if (!LANG.test(lang)) errs.push({ path: p, code: "unknown_language" });
    else if (!langs.includes(lang)) continue;
    else if (typeof s !== "string") errs.push({ path: p, code: "not_string" });
    else if (cpLength(s) > f.max) errs.push({ path: p, code: "too_long" });
    else if (CTRL_ANY.test(s) || (!f.multiline && /[\n\r\t]/.test(s))) errs.push({ path: p, code: "bad_character" });
  }
}

function checkField(v: unknown, f: Field, langs: string[], path: string, errs: SchemaError[]) {
  switch (f.k) {
    case "text":
      return checkI18n(v, f, langs, path, errs);
    case "bool":
      if (typeof v !== "boolean") errs.push({ path, code: "not_bool" });
      return;
    case "enum":
      if (typeof v !== "string" || !f.values.includes(v)) errs.push({ path, code: "bad_value" });
      return;
    case "date":
      if (typeof v !== "string" || !DATE.test(v)) errs.push({ path, code: "bad_date" });
      return;
    case "image":
      if (typeof v !== "string" || !MEDIA_PATH.test(v)) errs.push({ path, code: "bad_image" });
      return;
    case "consent":
      if (typeof v !== "string" || !Object.hasOwn(CONSENTS, v)) errs.push({ path, code: "unknown_consent" });
      return;
    case "consent_ref":
      if (typeof v !== "string" || !UUID.test(v)) errs.push({ path, code: "bad_consent" });
      return;
    case "person":
      if (typeof v !== "string") errs.push({ path, code: "not_string" });
      else if (cpLength(v) > f.max) errs.push({ path, code: "too_long" });
      else if (CTRL_ANY.test(v) || /[\n\r\t]/.test(v)) errs.push({ path, code: "bad_character" });
      else if (PERSON_BAD.test(v)) errs.push({ path, code: "not_a_name" });
      return;
    case "items":
      if (v === "all") return;
      if (!Array.isArray(v)) return errs.push({ path, code: "bad_items" });
      if (v.length > f.max) errs.push({ path, code: "too_many" });
      v.forEach((id, i) => {
        if (typeof id !== "string" || !ITEM_ID.test(id)) errs.push({ path: `${path}[${i}]`, code: "bad_id" });
      });
      if (new Set(v).size !== v.length) errs.push({ path, code: "duplicate_id" });
      return;
    case "list":
      if (!Array.isArray(v)) return errs.push({ path, code: "not_list" });
      if (v.length > f.max) errs.push({ path, code: "too_many" });
      v.forEach((item, i) => {
        const p = `${path}[${i}]`;
        if (!isObj(item)) return errs.push({ path: p, code: "not_object" });
        unknownKeys(item, Object.keys(f.of), p, errs);
        for (const [k, sub] of Object.entries(f.of)) if (k in item) checkField(item[k], sub, langs, `${p}.${k}`, errs);
      });
      return;
  }
}

function checkSection(s: unknown, langs: string[], path: string, errs: SchemaError[]): string | null {
  if (!isObj(s)) {
    errs.push({ path, code: "not_object" });
    return null;
  }
  unknownKeys(s, SECTION_KEYS, path, errs);
  const id = typeof s.id === "string" && SECTION_ID.test(s.id) ? s.id : null;
  if (!id) errs.push({ path: `${path}.id`, code: "bad_id" });
  const spec = typeof s.type === "string" && Object.hasOwn(LIBRARY, s.type) ? LIBRARY[s.type] : null;
  if (!spec) {
    errs.push({ path: `${path}.type`, code: "unknown_type" });
    return id;
  }
  if (s.version !== spec.version) errs.push({ path: `${path}.version`, code: "unknown_version" });
  if (!isObj(s.content)) errs.push({ path: `${path}.content`, code: "not_object" });
  else {
    unknownKeys(s.content, Object.keys(spec.fields), `${path}.content`, errs);
    for (const [k, f] of Object.entries(spec.fields)) {
      if (k in s.content) checkField(s.content[k], f, langs, `${path}.content.${k}`, errs);
    }
  }
  if (s.settings !== undefined) {
    if (!isObj(s.settings)) errs.push({ path: `${path}.settings`, code: "not_object" });
    else {
      unknownKeys(s.settings, BREAKPOINTS, `${path}.settings`, errs);
      for (const bp of BREAKPOINTS) {
        const b = s.settings[bp];
        if (b === undefined) continue;
        const p = `${path}.settings.${bp}`;
        if (!isObj(b)) {
          errs.push({ path: p, code: "not_object" });
          continue;
        }
        for (const [k, v] of Object.entries(b)) {
          const ok = SETTING_KEYS[k];
          if (!ok) errs.push({ path: `${p}.${k}`, code: "unknown_field" });
          else if (!ok(v)) errs.push({ path: `${p}.${k}`, code: "bad_value" });
        }
      }
    }
  }
  return id;
}

/**
 * Checks a site and its pages against section library v1.
 * `languages` are the active rows of `site_languages` (default: ar, en).
 */
export function validateSite(site: unknown, pages: unknown, languages: Language[] = DEFAULT_LANGUAGES): ValidationResult {
  const errs: SchemaError[] = [];
  const known = languages.map((l) => l.code);
  let langs: string[] = [];

  if (!isObj(site)) errs.push({ path: "site", code: "not_object" });
  else {
    if (typeof site.subdomain !== "string" || !SUBDOMAIN.test(site.subdomain)) {
      errs.push({ path: "site.subdomain", code: "bad_subdomain" });
    }
    const def = site.default_lang;
    if (typeof def !== "string" || !LANG.test(def) || !known.includes(def)) {
      errs.push({ path: "site.default_lang", code: "unknown_language" });
    } else langs.push(def);
    if (!Array.isArray(site.extra_langs)) errs.push({ path: "site.extra_langs", code: "not_list" });
    else {
      site.extra_langs.forEach((l, i) => {
        const p = `site.extra_langs[${i}]`;
        if (typeof l !== "string" || !known.includes(l)) errs.push({ path: p, code: "unknown_language" });
        else if (langs.includes(l)) errs.push({ path: p, code: "duplicate_language" });
        else langs.push(l);
      });
    }
    if (site.theme != null) {
      if (!isObj(site.theme)) errs.push({ path: "site.theme", code: "not_object" });
      else {
        for (const [k, v] of Object.entries(site.theme)) {
          const allowed = THEME_KEYS[k];
          if (!allowed) errs.push({ path: `site.theme.${k}`, code: "unknown_field" });
          else if (typeof v !== "string" || !allowed.includes(v)) errs.push({ path: `site.theme.${k}`, code: "bad_value" });
        }
      }
    }
    // Settings are the site row's own switches; phone and WhatsApp numbers the renderer cannot use are
    // left out of the page (escape.ts), so they never block a publish. Other keys are ignored.
    if (site.settings != null) {
      if (!isObj(site.settings)) errs.push({ path: "site.settings", code: "not_object" });
      else if (site.settings.show_prices != null && typeof site.settings.show_prices !== "boolean") {
        errs.push({ path: "site.settings.show_prices", code: "not_bool" });
      }
    }
  }
  if (langs.length === 0) langs = known.slice(0, 1);
  // Texts are checked in the languages the site publishes (the ones that get rendered).
  const textLangs = langs;

  if (!Array.isArray(pages)) errs.push({ path: "pages", code: "not_list" });
  else {
    if (pages.length === 0) errs.push({ path: "pages", code: "no_home" });
    if (pages.length > MAX_PAGES) errs.push({ path: "pages", code: "too_many" });
    const slugs = new Set<string>();
    let homes = 0;
    pages.forEach((pg, i) => {
      const p = `pages[${i}]`;
      if (!isObj(pg)) return errs.push({ path: p, code: "not_object" });
      const slug = pg.slug;
      if (slug === "") homes++;
      else if (typeof slug !== "string" || !SLUG.test(slug) || RESERVED_SLUGS.has(slug) || known.includes(slug)) {
        errs.push({ path: `${p}.slug`, code: "bad_slug" });
      }
      if (typeof slug === "string") {
        if (slugs.has(slug)) errs.push({ path: `${p}.slug`, code: "duplicate_slug" });
        slugs.add(slug);
      }
      if (pg.kind !== "home" && pg.kind !== "page" && pg.kind !== "landing") errs.push({ path: `${p}.kind`, code: "bad_value" });
      // A page without a title falls back to the clinic name.
      if (pg.title != null) checkI18n(pg.title, { max: 80 }, textLangs, `${p}.title`, errs);
      const d = pg.draft;
      if (!isObj(d)) return errs.push({ path: `${p}.draft`, code: "not_object" });
      unknownKeys(d, ["v", "sections"], `${p}.draft`, errs);
      if (d.v !== SCHEMA_VERSION) errs.push({ path: `${p}.draft.v`, code: "unknown_version" });
      if (!Array.isArray(d.sections)) return errs.push({ path: `${p}.draft.sections`, code: "not_list" });
      if (d.sections.length > MAX_SECTIONS) errs.push({ path: `${p}.draft.sections`, code: "too_many" });
      const ids = new Set<string>();
      d.sections.forEach((s, j) => {
        const sp = `${p}.draft.sections[${j}]`;
        const id = checkSection(s, textLangs, sp, errs);
        if (id) {
          if (ids.has(id)) errs.push({ path: `${sp}.id`, code: "duplicate_id" });
          ids.add(id);
        }
      });
    });
    if (Array.isArray(pages) && pages.length > 0 && homes !== 1) errs.push({ path: "pages", code: "no_home" });
  }
  return { ok: errs.length === 0, errors: errs };
}

/** One item the publish check refuses: page slug, section id and type, item number (1-based) and why. */
export interface ConsentGap {
  page: string;
  section: string;
  type: string;
  item: number;
  code: "consent_missing" | "consent_unknown";
}

/**
 * Items of `testimonials` / `before_after` that may not be published: a testimonial without `consented: true`, a
 * before / after pair whose `consent` is missing or not one of `consents` (ids of the site's recorded, not withdrawn
 * consents of kind before_after). Same rule as SQL `_site_consent_gaps` (the publish backstop).
 */
export function consentGaps(pages: unknown, consents: readonly string[]): ConsentGap[] {
  const out: ConsentGap[] = [];
  if (!Array.isArray(pages)) return out;
  const ok = new Set(consents);
  for (const pg of pages) {
    if (!isObj(pg) || !isObj(pg.draft) || !Array.isArray(pg.draft.sections)) continue;
    const slug = typeof pg.slug === "string" ? pg.slug : "";
    for (const s of pg.draft.sections) {
      if (!isObj(s) || !isObj(s.content)) continue;
      const id = typeof s.id === "string" ? s.id : "";
      if (s.type === "testimonials" && Array.isArray(s.content.items)) {
        s.content.items.forEach((it, i) => {
          if (!isObj(it) || it.consented !== true) out.push({ page: slug, section: id, type: "testimonials", item: i + 1, code: "consent_missing" });
        });
      } else if (s.type === "before_after" && Array.isArray(s.content.pairs)) {
        s.content.pairs.forEach((it, i) => {
          const ref = isObj(it) ? it.consent : undefined;
          if (typeof ref !== "string" || ref === "") out.push({ page: slug, section: id, type: "before_after", item: i + 1, code: "consent_missing" });
          else if (!ok.has(ref)) out.push({ page: slug, section: id, type: "before_after", item: i + 1, code: "consent_unknown" });
        });
      }
    }
  }
  return out;
}

/** Short human summary of schema errors, e.g. `pages[0].draft.sections[2].content.title.ar too_long`. */
export function errorDetail(errors: SchemaError[], max = 3): string {
  const head = errors.slice(0, max).map((e) => `${e.path} ${e.code}`).join("; ");
  return errors.length > max ? `${head} (+${errors.length - max} more)` : head;
}
