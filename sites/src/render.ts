// The renderer (T011, builder v2 spec 025): site + pages + clinic data snapshot → static files, one tree per language
// (`/` for the default language, `/<lang>/` for the others). Every page is a builder v2 tree; v1 drafts are upgraded
// on read (upgrade.ts) and render with the same meaning. Pure function: no dates, no random values, no I/O.

import { cleanRedirects } from "./redirects.ts";
import type { Doctor, I18n, Language, OutputFile, Page, RenderOptions, SchemaError, Site, SiteData } from "./types.ts";
import { isStock } from "./stock.ts";
import type { Node } from "./catalog.ts";
import { DEFAULT_LANGUAGES } from "./i18n.ts";
import { clean, escAttr, escHtml, safeUrl } from "./escape.ts";
import { validateSite } from "./schema.ts";
import { resolveTheme } from "./theme.ts";
import { buildCss2 } from "./css2.ts";
import { FORM_JS } from "./client/form_js.ts";
import { BOOKING_JS } from "./client/booking_js.ts";
import { UI_JS } from "./client/ui_js.ts";
import { pixelAllowed, pixelLoader, pixelOf } from "./pixel.ts";
import { upgradePages } from "./upgrade.ts";
import type { PageV2, Shared2 } from "./render2.ts";
import { canvasParts, compileSheets, CSP2, ga4Of, gaLoader, pageCssFile, pageNeeds, pagePath, renderPageV2, sectionPreview } from "./render2.ts";
import { codeFiles, codeOrigin } from "./code.ts";
import { clinicVertical, heldLanding, kinServices, listVertical, pageFacts, prepDraft, siteFacts, stockIds } from "./honesty.ts";
import type { PageDraftV2 } from "./catalog.ts";
import { adaptPages } from "./adapt.ts";

export { clean, escAttr, escHtml, escParagraphs, jsonAttr, safeImage, safeUrl } from "./escape.ts";
export { pagePath } from "./render2.ts";

export const RENDERER_VERSION = "2.0.0";

/** Content-Security-Policy of a published page without embeds (the per-page policy adds frame hosts, pageCsp). */
export const CSP = CSP2;

/** The same policy as a `<meta>` (browsers ignore `frame-ancestors` there; the header carries it). */
export const CSP_META = CSP.replace(/; frame-ancestors 'none'$/, "");

/** Headers the Worker adds to every page and asset. */
export const SECURITY_HEADERS: Record<string, string> = {
  "Content-Security-Policy": CSP,
  "X-Content-Type-Options": "nosniff",
  "Referrer-Policy": "strict-origin-when-cross-origin",
  "X-Frame-Options": "DENY",
  "Permissions-Policy": "camera=(), microphone=(), geolocation=(), payment=(), usb=()",
  "Cross-Origin-Opener-Policy": "same-origin",
};

export const CONTENT_TYPES = {
  html: "text/html; charset=utf-8",
  css: "text/css; charset=utf-8",
  js: "text/javascript; charset=utf-8",
  txt: "text/plain; charset=utf-8",
  xml: "application/xml; charset=utf-8",
};

/** Page budget (spec 025 SC): HTML + CSS + JS of one page, before images. */
export const PAGE_BUDGET_BYTES = 200 * 1024;

export class InvalidSiteError extends Error {
  errors: SchemaError[];
  constructor(errors: SchemaError[]) {
    super("invalid_site");
    this.name = "InvalidSiteError";
    this.errors = errors;
  }
}

/** File of a page in a language, e.g. `index.html`, `en/privacy/index.html`. */
export function pageFile(slug: string, lang: string, def: string): string {
  return pagePath(slug, lang, def).slice(1) + "index.html";
}

/**
 * Renders every page in every language of the site.
 * Throws `InvalidSiteError` when the site or a page fails `validateSite`.
 * HTML files carry `frames`: the allow-listed frame keys the page uses (the Worker adds them to the CSP header).
 */
/** Infra round: the version's redirect table (src/redirects.ts), read by the Worker. */
export const REDIRECTS_FILE = "_redirects.json";

export function render(siteIn: Site, pagesIn: Page[], dataIn: SiteData, opts: RenderOptions = {}): OutputFile[] {
  const known = opts.languages ?? DEFAULT_LANGUAGES;
  const v = validateSite(siteIn, pagesIn, known);
  if (!v.ok) throw new InvalidSiteError(v.errors);
  const sh = shared(siteIn, pagesIn, dataIn, opts, known);
  const { site, pages, langs, def, origin } = sh;
  const files: OutputFile[] = [];
  const need = { form: false, booking: false, ui: false };
  for (const page of pages) {
    const n = pageNeeds(sh, page);
    need.form ||= n.form;
    need.booking ||= n.booking;
    need.ui ||= n.ui;
  }
  for (const lang of langs) {
    for (const page of pages) {
      const frames = [...pageNeeds(sh, page).frames, ...(ga4Of(sh) ? ["ga"] : [])].sort();
      files.push({ path: pageFile(page.slug, lang.code, def), type: CONTENT_TYPES.html, body: renderPageV2(sh, page, lang), ...(frames.length ? { frames } : {}) });
    }
    const home = pages.find((p) => p.slug === "")!;
    files.push({ path: (lang.code === def ? "" : lang.code + "/") + "404.html", type: CONTENT_TYPES.html, body: renderPageV2(sh, home, lang, true) });
  }
  files.push({ path: "assets/site.css", type: CONTENT_TYPES.css, body: sh.css });
  for (const [slug, css] of sh.pageCss) if (css) files.push({ path: pageCssFile(slug), type: CONTENT_TYPES.css, body: css + "\n" });
  if (sh.px && pages.some((p) => pixelAllowed(site.subdomain, p.slug))) {
    files.push({ path: "assets/px.js", type: CONTENT_TYPES.js, body: pixelLoader(sh.px) });
  }
  const ga = ga4Of(sh);
  if (ga) files.push({ path: "assets/an.js", type: CONTENT_TYPES.js, body: gaLoader(ga) });
  if (need.form) files.push({ path: "assets/form.js", type: CONTENT_TYPES.js, body: FORM_JS });
  if (need.booking) files.push({ path: "assets/booking.js", type: CONTENT_TYPES.js, body: BOOKING_JS });
  if (need.ui) files.push({ path: "assets/ui.js", type: CONTENT_TYPES.js, body: UI_JS });
  // Custom code (spec 025): each element is its own document, served only from the separate code origin.
  if (sh.codeOn) files.push(...codeFiles(pages));
  files.push({
    path: "robots.txt",
    type: CONTENT_TYPES.txt,
    body: opts.preview ? "User-agent: *\nDisallow: /\n" : `User-agent: *\nAllow: /\nSitemap: ${origin}/sitemap.xml\n`,
  });
  files.push({ path: "sitemap.xml", type: CONTENT_TYPES.xml, body: sitemap(sh) });
  // Infra round: the owner's redirects (home page settings), read by the Worker before any page (never served itself:
  // every `/_…` path is refused on the site's own origin).
  const redirects = cleanRedirects(pages.find((p) => p.slug === "")?.draft.page?.redirects, [new URL(origin).hostname]);
  if (redirects.length && !opts.preview) files.push({ path: REDIRECTS_FILE, type: "application/json", body: JSON.stringify(redirects) });
  return files;
}

function shared(siteIn: Site, pagesIn: Page[], dataIn: SiteData, opts: RenderOptions, known: Language[]): Shared2 & { codeOn: boolean } {
  // Only what the renderer reads: the rows of `site_publish_begin` carry more columns.
  const site = pickSite(siteIn);
  const data = normaliseData(dataIn);
  // A clinic without a usable name still gets a header and a title: its subdomain.
  if (!Object.keys(data.clinic.name).length) data.clinic.name = { [siteIn.default_lang]: siteIn.subdomain };
  const theme = resolveTheme(site.theme, data);
  const upgraded = upgradePages(pagesIn.map(pickPage), theme.style) as unknown as PageV2[];
  // The honesty layer (honesty.ts): sample content and authoring notes are badged in the editor and its preview and
  // left out of the published page; claims need their data; copy follows the clinic's vertical.
  const st = (site.settings ?? {}) as { vertical?: string };
  const homeSet = upgraded.find((p) => p.slug === "")?.draft.page as { vertical?: string } | undefined;
  const honesty = {
    examples: opts.examples ?? (opts.editor || opts.preview ? "badge" : "hide"),
    vertical: clinicVertical(data, st.vertical ?? homeSet?.vertical),
    facts: siteFacts(data, upgraded.map((p) => p.draft as PageDraftV2)),
    theme: typeof (site.theme as { pack?: unknown } | undefined)?.pack === "string" ? (site.theme as { pack: string }).pack : undefined,
  };
  const hon = { ...honesty, docV: listVertical(data.doctors ?? [], honesty.vertical), svcV: listVertical(data.services ?? [], honesty.vertical) };
  // Fix round 2: a landing that sells one of the clinic's services (`page.sells`) gets that service's facts (`sold`,
  // `sold_price`) and shows its real price («يبدأ من 350 ج.م», `{price}` / `{service}` tokens).
  // Fix round 4 (CRITIQUE4 P0-2): a landing that sells a treatment the clinic does not offer (no service of its kind,
  // none picked) stays in the editor but is left out of the published site; the pre-publish panel says why.
  const live = honesty.examples === "hide" ? upgraded.filter((p) => !(p.slug && heldLanding(data, p.draft.page, honesty.vertical))) : upgraded;
  // Fix round 6 (CRITIQUE6 P1-2): the home page is prepared first; a site page (About, services… not a landing) steps
  // away from the home's photos when the theme has another fitting one, so About is not a copy of Home.
  let homePics: Set<string> | undefined;
  const prepOne = (p: typeof live[number]) => {
    const pf = pageFacts(data, p.draft.page, honesty.facts, p.draft.sections, honesty.vertical);
    const sellKin = pf.sold ? kinServices(data, p.draft.page, honesty.vertical).map((x) => x.id) : null;
    const pv = typeof (p.draft.page as { sells_vertical?: unknown } | undefined)?.sells_vertical === "string" ? (p.draft.page as { sells_vertical: string }).sells_vertical : undefined;
    const soft = p.slug && (p as { kind?: string }).kind !== "landing" ? homePics : undefined;
    const draft = prepDraft(p.draft, { ...hon, facts: pf.facts, ...(pv ? { pv } : {}), ...(soft ? { soft } : {}) });
    if (!p.slug) homePics = stockIds([draft.sections]);
    return { ...p, sold: pf.sold, bundle: pf.bundle, sellKin, draft };
  };
  const homeFirst = live.filter((p) => !p.slug).map(prepOne);
  const prepped = live.map((p) => (p.slug ? prepOne(p) : homeFirst.shift()!));
  const pages = adaptPages(prepped, data, honesty.examples === "hide");
  const def = site.default_lang;
  const langs = [def, ...site.extra_langs].map((code) => known.find((l) => l.code === code)!).filter(Boolean);
  const sub = site.subdomain;
  const root = opts.rootDomain ?? "bondxtech.com";
  const origin = (opts.origin && safeUrl(opts.origin)?.replace(/\/+$/, "")) || `https://${sub}.${root}`;
  const home = pages.find((p) => p.slug === "");
  const header = (home?.draft.header as Node | undefined) ?? null;
  const footer = (home?.draft.footer as Node | undefined) ?? null;
  const sheets = compileSheets({ pages, header, footer }, opts.media);
  const codeOn = (site.settings as { custom_code?: string } | undefined)?.custom_code !== "off";
  return {
    site, pages, data, langs, def, origin, opts, theme,
    css: buildCss2(theme, sheets.chrome, typeof (site.theme as { pack?: unknown } | undefined)?.pack === "string"),
    pageCss: sheets.pages,
    styled: sheets.styled,
    px: opts.preview ? null : pixelOf(opts.pixel),
    variants: variantMap(opts.variants, pages as unknown as Page[]),
    header, footer,
    codeOn,
    code: codeOn ? { base: opts.codeBase ?? `${codeOrigin(sub, root)}/0/`, origin: codeOrigin(sub, root) } : null,
    honesty,
  };
}

// ---------------------------------------------------------------------------------------------------- editor preview
/**
 * Editor preview: the same section HTML the published page holds, without validating first (a draft being typed may
 * be invalid for a moment; every text is still escaped). A section that throws or renders nothing gives `html: null`.
 * `css` is `assets/site.css` followed by the page's generated stylesheet.
 */
export interface SectionPreview {
  css: string;
  bodyClass: string;
  lang: string;
  dir: "rtl" | "ltr";
  sections: { id: string; html: string | null }[];
}

function langsFor(site: Site, known: Language[]): Language[] {
  const codes = [site.default_lang, ...(Array.isArray(site.extra_langs) ? site.extra_langs : [])];
  const out = codes.map((code) => known.find((l) => l.code === code)).filter((l): l is Language => !!l);
  return out.length ? out : known.slice(0, 1);
}

function previewShared(siteIn: Site, pagesIn: Page[], dataIn: SiteData, opts: RenderOptions) {
  const known = opts.languages ?? DEFAULT_LANGUAGES;
  const siteFixed = { ...siteIn, extra_langs: langsFor(siteIn, known).slice(1).map((l) => l.code) };
  return shared(siteFixed, pagesIn, dataIn, { ...opts, preview: true }, langsFor(siteIn, known));
}

export function previewSections(siteIn: Site, pagesIn: Page[], dataIn: SiteData, slug: string, langCode: string,
  opts: RenderOptions = {}): SectionPreview {
  const sh = previewShared(siteIn, pagesIn, dataIn, opts);
  const page = sh.pages.find((p) => p.slug === slug) ?? sh.pages[0];
  const lang = sh.langs.find((l) => l.code === langCode) ?? sh.langs[0];
  const list: Node[] = [...(page.slug === "" && sh.header ? [sh.header] : []), ...page.draft.sections, ...(page.slug === "" && sh.footer ? [sh.footer] : [])];
  const sections = list.map((n) => {
    try {
      return { id: n.id, html: sectionPreview(sh, page, lang, n) };
    } catch {
      return { id: n.id, html: null };
    }
  });
  return { css: sh.css + (sh.pageCss.get(page.slug) ?? ""), bodyClass: `v2 v3 th-${sh.theme.key} st-${sh.theme.style} k-${page.kind}`, lang: lang.code, dir: lang.dir, sections };
}

/** One whole page as the visitor gets it (header, menu, dock), for the editor's preview frame. Not validated. */
export function previewPage(siteIn: Site, pagesIn: Page[], dataIn: SiteData, slug: string, langCode: string,
  opts: RenderOptions = {}): { html: string; css: string } {
  const sh = previewShared(siteIn, pagesIn, dataIn, opts);
  const page = sh.pages.find((p) => p.slug === slug) ?? sh.pages[0];
  const lang = sh.langs.find((l) => l.code === langCode) ?? sh.langs[0];
  return { html: renderPageV2(sh, page, lang), css: sh.css + (sh.pageCss.get(page.slug) ?? "") };
}

/** The editor canvas (spec 025 Phase B): see `canvasParts`. Not validated (a draft being edited may be invalid for a
 * moment; every text is still escaped). Pass the other pages with empty sections: only their slugs and titles matter. */
export interface CanvasRender extends ReturnType<typeof canvasParts> {
  css: string;
  bodyClass: string;
  lang: string;
  dir: "rtl" | "ltr";
}
export function editorCanvas(siteIn: Site, pagesIn: Page[], dataIn: SiteData, slug: string, langCode: string,
  opts: RenderOptions = {}, only?: Set<string>): CanvasRender {
  const sh = previewShared(siteIn, pagesIn, dataIn, { ...opts, editor: true });
  const page = sh.pages.find((p) => p.slug === slug) ?? sh.pages[0];
  const lang = sh.langs.find((l) => l.code === langCode) ?? sh.langs[0];
  const parts = canvasParts(sh, page, lang, only);
  return { ...parts, css: sh.css + (sh.pageCss.get(page.slug) ?? ""), bodyClass: `v2 v3 th-${sh.theme.key} st-${sh.theme.style} k-${page.kind}`, lang: lang.code, dir: lang.dir };
}

/** B slug → A slug, kept only when both pages are in this render and B is not itself a page A. */
function variantMap(v: Record<string, string> | undefined, pages: Page[]): Record<string, string> {
  const out: Record<string, string> = {};
  if (!v || typeof v !== "object") return out;
  const slugs = new Set(pages.map((p) => p.slug));
  for (const [b, a] of Object.entries(v)) {
    if (typeof a === "string" && b !== a && slugs.has(b) && slugs.has(a) && !(a in v)) out[b] = a;
  }
  return out;
}

function sitemap(sh: Shared2): string {
  const urls = sh.pages.filter((p) => !(p.slug in sh.variants) && p.draft.page?.noindex !== true).flatMap((p) =>
    sh.langs.map((l) =>
      `<url><loc>${escHtml(sh.origin + pagePath(p.slug, l.code, sh.def))}</loc>${
        sh.langs.map((a) =>
          `<xhtml:link rel="alternate" hreflang="${escAttr(a.code)}" href="${escAttr(sh.origin + pagePath(p.slug, a.code, sh.def))}"/>`
        ).join("")
      }</url>`
    )
  ).join("");
  return `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">${urls}</urlset>\n`;
}

function pickSite(s: Site): Site {
  const st = s.settings && typeof s.settings === "object" ? s.settings as Record<string, unknown> : {};
  return {
    subdomain: s.subdomain,
    default_lang: s.default_lang,
    extra_langs: s.extra_langs,
    theme: s.theme && typeof s.theme === "object" ? s.theme : undefined,
    settings: {
      show_prices: st.show_prices === true,
      phone: typeof st.phone === "string" ? st.phone : null,
      whatsapp: typeof st.whatsapp === "string" ? st.whatsapp : null,
      ...(st.custom_code === "off" ? { custom_code: "off" } : {}),
      // Fix round: the header's short name (phones) and the clinic's vertical when the owner set them.
      ...(typeof st.short_name === "string" && st.short_name.trim() ? { short_name: st.short_name.trim().slice(0, 24) } : {}),
      ...(typeof st.vertical === "string" ? { vertical: st.vertical } : {}),
      // Platform credit footer (spec 025): only the platform console sets it.
      ...(st.credit_footer === "off" || st.credit_footer === "light" ? { credit_footer: st.credit_footer } : {}),
    } as Site["settings"],
  };
}

function pickPage(p: Page): Page {
  return { slug: p.slug, kind: p.kind, title: p.title && typeof p.title === "object" ? p.title : {}, draft: p.draft };
}

/** Longest clinic data text kept (names, titles, specialties, addresses); longer is cut with "…". */
export const DATA_TEXT_MAX = 160;
/** At most this many rows of each list are rendered (a `"all"` section shows the first ones). */
export const DATA_MAX_ROWS = 200;
const HHMM = /^([01]?\d|2[0-3]):([0-5]\d)(:[0-5]\d(\.\d+)?)?$/;

/** A clinic data text map: string values only, control characters removed, one line, clamped. Empty → `{}`. */
function dataText(v: unknown, max = DATA_TEXT_MAX): I18n {
  const out: I18n = {};
  if (typeof v === "string") v = { _: v };
  if (!v || typeof v !== "object" || Array.isArray(v)) return out;
  for (const [k, x] of Object.entries(v as Record<string, unknown>)) {
    if (typeof x !== "string" && typeof x !== "number") continue;
    const t = clean(String(x)).replace(/\s+/g, " ").trim();
    if (!t) continue;
    const cps = [...t];
    out[k] = cps.length <= max ? t : cps.slice(0, max - 1).join("").trimEnd() + "…";
  }
  // A bare string (no language) belongs to every language through the fallback.
  if ("_" in out) {
    const t = out._;
    delete out._;
    if (!Object.keys(out).length) out.ar = t;
  }
  return out;
}

const textOrNull = (v: unknown, max?: number): I18n | null => {
  const t = dataText(v, max);
  return Object.keys(t).length ? t : null;
};

function hhmm(v: unknown): string | null {
  if (typeof v !== "string") return null;
  const m = HHMM.exec(v.trim());
  return m ? `${m[1].padStart(2, "0")}:${m[2]}` : null;
}

/**
 * Sanitised copy of the clinic data snapshot (FR-010b): real clinic data is messy (empty names, missing
 * English, long texts, odd phones, no hours, prices 0 or null, many rows). Bad items are cut, cleaned or
 * left out here so that clinic data never makes a render fail; only the owner's own content is validated.
 */
export function normaliseData(d: SiteData): SiteData {
  const src = (d && typeof d === "object" ? d : {}) as Partial<SiteData>;
  const rows = (v: unknown): Record<string, unknown>[] =>
    (Array.isArray(v) ? v : []).filter((x): x is Record<string, unknown> => !!x && typeof x === "object" && !Array.isArray(x))
      .filter((x) => (typeof x.id === "string" && x.id !== "") || (typeof x.id === "number" && Number.isFinite(x.id)));
  const seen = new Set<string>();
  const unique = <T extends { id: string }>(list: T[]) =>
    list.filter((x) => (seen.has(x.id) ? false : (seen.add(x.id), true))).slice(0, DATA_MAX_ROWS);
  const named = <T extends { name: I18n }>(list: T[]) => list.filter((x) => Object.keys(x.name).length > 0);
  const str = (v: unknown) => (typeof v === "string" && v.trim() ? v.trim() : null);
  const clinic = (src.clinic && typeof src.clinic === "object" ? src.clinic : {}) as Partial<SiteData["clinic"]>;
  const brand = clinic.brand && typeof clinic.brand === "object" ? clinic.brand : null;

  seen.clear();
  const branches = unique(named(rows(src.branches).map((b) => ({
    id: String(b.id),
    name: dataText(b.name),
    address: textOrNull(b.address, 300),
    phone: str(b.phone),
    map_url: str(b.map_url),
    hours: (Array.isArray(b.hours) ? b.hours : []).flatMap((h) => {
      if (!h || typeof h !== "object") return [];
      const r = h as Record<string, unknown>;
      const day = Number(r.day);
      const open = hhmm(r.open), close = hhmm(r.close);
      return Number.isInteger(day) && day >= 0 && day <= 6 && open && close ? [{ day, open, close }] : [];
    }).slice(0, 50),
  }))));
  seen.clear();
  const doctors = unique(named(rows(src.doctors).map((x) => ({
    id: String(x.id),
    name: dataText(x.name),
    title: textOrNull(x.title, 80),
    specialty: textOrNull(x.specialty),
    ...profileOf(x),
  }))));
  seen.clear();
  const services = unique(named(rows(src.services).map((x) => {
    const price = typeof x.price === "string" && x.price.trim() !== "" ? Number(x.price) : x.price;
    return {
      id: String(x.id),
      name: dataText(x.name),
      specialty: textOrNull(x.specialty),
      // 0, negative, absurd or not a number: no price shown.
      price: typeof price === "number" && Number.isFinite(price) && price > 0 && price < 1e9 ? price : null,
    };
  })));
  const cur = str(src.currency);
  return {
    clinic: {
      name: dataText(clinic.name, 80),
      logo_url: str(clinic.logo_url),
      brand: brand ? { primary: str(brand.primary), accent: str(brand.accent) } : null,
    },
    phone: str(src.phone),
    whatsapp: str(src.whatsapp),
    show_prices: src.show_prices === true,
    currency: cur && /^[A-Z]{3}$/.test(cur) ? cur : null,
    branches,
    doctors,
    services,
    ...(src.proof && typeof src.proof === "object" && !Array.isArray(src.proof) ? { proof: src.proof as SiteData["proof"] } : {}),
  };
}

/** The doctor's website profile (spec 026 gaps), kept only where well-formed; the widgets re-check each part. */
function profileOf(x: Record<string, unknown>): Partial<Doctor> {
  const out: Partial<Doctor> = {};
  const pct = (v: unknown) => (typeof v === "number" && Number.isFinite(v) && v >= 0 && v <= 100 ? Math.round(v) : undefined);
  if (typeof x.photo === "string" && x.photo) out.photo = x.photo;
  if (isStock(x.stock)) out.stock = x.stock;
  if (pct(x.fx) !== undefined) out.fx = pct(x.fx);
  if (pct(x.fy) !== undefined) out.fy = pct(x.fy);
  const creds = (Array.isArray(x.creds) ? x.creds : []).map((c) => dataText(c, 120)).filter((t) => Object.keys(t).length).slice(0, 8);
  if (creds.length) out.creds = creds;
  const langs = (Array.isArray(x.langs) ? x.langs : []).filter((v): v is string => typeof v === "string" && !!v.trim()).map((v) => v.trim().slice(0, 24)).slice(0, 6);
  if (langs.length) out.langs = langs;
  const bio = textOrNull(x.bio, 600);
  if (bio) out.bio = bio;
  if (x.featured === true) out.featured = true;
  if (typeof x.since === "number" && Number.isInteger(x.since) && x.since >= 1950 && x.since <= 2100) out.since = x.since;
  return out;
}
