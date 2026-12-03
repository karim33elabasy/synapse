// Section library v1 and `validateSite` (contracts/section-schema.md, FR-003).
// The Worker refuses to render anything that fails this check.

import type { Language, SchemaError, ValidationResult } from "./types.ts";
import { DEFAULT_LANGUAGES, CONSENTS } from "./i18n.ts";
import { CORNERS, FONTS, NUMERALS, PALETTES, STYLES } from "./theme.ts";
import { validateDraftV2, walkNodes } from "./schema2.ts";
import { BUTTON_STYLES, FONT_KEYS, HEX, MAX_SWATCHES, THEME_COLOR_KEYS } from "./catalog.ts";
import { THEME_KEYS as THEME_PACKS } from "./themes/types.ts";

export const SCHEMA_VERSION = 1;
export const MAX_PAGES = 20;
export const MAX_SECTIONS = 30;

export type { Field, SectionSpec } from "./library1.ts";
export { LIBRARY } from "./library1.ts";
import type { Field } from "./library1.ts";
import { LIBRARY } from "./library1.ts";
import { sampleOf } from "./samples.ts";

/** Sections that show people and need consent per item before publishing (SEC-022). */
export const CONSENT_TYPES = ["testimonials", "before_after"] as const;

/** Path of an image uploaded to the site's media (`/media/<32 hex>.<ext>`). */
export const MEDIA_PATH = /^\/media\/[0-9a-f]{32}\.(webp|jpg|png)$/;
/** A picture a page may hold: the site's own media or a platform sample picture (`/_lib/samples/<name>.webp`). */
export const isImagePath = (v: unknown): v is string => typeof v === "string" && (MEDIA_PATH.test(v) || sampleOf(v) !== null);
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
  // v2 (spec 025): the self-hosted fonts join the system stacks.
  font: [...new Set([...Object.keys(FONTS), ...FONT_KEYS])],
  font_heading: FONT_KEYS,
  corners: Object.keys(CORNERS),
  style: STYLES,
  buttons: BUTTON_STYLES,
  // Spec 026: the design-language theme and the numerals of the site.
  pack: THEME_PACKS,
  numerals: NUMERALS,
};

export function isObj(v: unknown): v is Record<string, unknown> {
  return typeof v === "object" && v !== null && !Array.isArray(v);
}

export function unknownKeys(o: Record<string, unknown>, allowed: readonly string[], path: string, errs: SchemaError[]) {
  for (const k of Object.keys(o)) if (!allowed.includes(k)) errs.push({ path: `${path}.${k}`, code: "unknown_field" });
}

export function cpLength(s: string): number {
  let n = 0;
  for (const _ of s) n++;
  return n;
}

// Text maps may hold any language (a template carries ar and en even for an Arabic-only
// site, and the Worker passes only the site's own languages): texts of a well-formed language
// code the site does not publish are never rendered, so they are ignored, not refused.
// Only a malformed key is an error.
export function checkI18n(v: unknown, f: { max: number; multiline?: boolean }, langs: string[], path: string, errs: SchemaError[]) {
  if (!isObj(v)) return errs.push({ path, code: "not_text_map" });
  for (const [lang, s] of Object.entries(v)) {
    const p = `${path}.${lang}`;
    // Fix round (honesty.ts): `v` holds the text's variants per clinic vertical, each a text map.
    if (lang === "v") {
      if (!isObj(s)) errs.push({ path: p, code: "not_object" });
      else for (const [k, m] of Object.entries(s)) {
        if (!/^(dental|derma|pediatrics|physio|eye|ivf|general|polyclinic)$/.test(k)) errs.push({ path: `${p}.${k}`, code: "unknown_field" });
        else if (isObj(m) && "v" in m) errs.push({ path: `${p}.${k}.v`, code: "unknown_field" });
        else checkI18n(m, f, langs, `${p}.${k}`, errs);
      }
      continue;
    }
    if (!LANG.test(lang)) errs.push({ path: p, code: "unknown_language" });
    else if (!langs.includes(lang)) continue;
    else if (typeof s !== "string") errs.push({ path: p, code: "not_string" });
    else if (cpLength(s) > f.max) errs.push({ path: p, code: "too_long" });
    else if (CTRL_ANY.test(s) || (!f.multiline && /[\n\r\t]/.test(s))) errs.push({ path: p, code: "bad_character" });
  }
}

export function checkField(v: unknown, f: Field, langs: string[], path: string, errs: SchemaError[]) {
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
      if (!isImagePath(v)) errs.push({ path, code: "bad_image" });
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
export function validateSite(site: unknown, pages: unknown, languages: Language[] = DEFAULT_LANGUAGES,
  opts: { customCode?: boolean } = {}): ValidationResult {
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
          if (k === "colors") {
            // v2 design tokens: theme colours as #rrggbb, changed in one place for the whole site.
            if (!isObj(v)) errs.push({ path: "site.theme.colors", code: "not_object" });
            else for (const [ck, cv] of Object.entries(v)) {
              if (!(THEME_COLOR_KEYS as readonly string[]).includes(ck)) errs.push({ path: `site.theme.colors.${ck}`, code: "unknown_field" });
              else if (typeof cv !== "string" || !HEX.test(cv)) errs.push({ path: `site.theme.colors.${ck}`, code: "bad_color" });
            }
            continue;
          }
          if (k === "swatches") {
            // Up to 6 named brand swatches: [{name, hex}], referenced by elements as `sw-<name>`.
            if (!Array.isArray(v) || v.length > MAX_SWATCHES) errs.push({ path: "site.theme.swatches", code: "too_many" });
            else v.forEach((x, i) => {
              if (!isObj(x) || typeof x.name !== "string" || !/^[a-z0-9]{1,12}$/.test(x.name) || typeof x.hex !== "string" || !HEX.test(x.hex) ||
                Object.keys(x).some((kk) => kk !== "name" && kk !== "hex")) errs.push({ path: `site.theme.swatches[${i}]`, code: "bad_value" });
            });
            continue;
          }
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
      // Builder v2 (spec 025): `{schema: 2, …}` drafts are checked against the catalogue (schema2.ts).
      // `customCode: false` (templates without the platform's consent): custom code elements are refused.
      if ("schema" in d) return validateDraftV2(d, textLangs, `${p}.draft`, errs, slug === "", opts.customCode !== false);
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
    // v2: the same widgets anywhere in the tree (the section id is the widget's node id).
    const nodes = pg.draft.schema === 2 ? [...walkNodes(pg.draft)].map((x) => ({ id: x.node.id, type: x.node.type, content: x.node.props }))
      : pg.draft.sections;
    for (const s of nodes) {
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
