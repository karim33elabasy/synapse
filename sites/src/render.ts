// The renderer (T011): site + pages + clinic data snapshot → static files, one
// tree per language (`/` for the default language, `/<lang>/` for the others).
// Pure function: no dates, no random values, no I/O. Same input → same bytes.

import type { I18n, Language, OutputFile, Page, RenderOptions, Section, SchemaError, Site, SiteData } from "./types.ts";
import { DEFAULT_LANGUAGES, pick, uiFor } from "./i18n.ts";
import { clean, e164, escAttr, escHtml, phoneText, safeImage, safeUrl, telUrl, waUrl } from "./escape.ts";
import { validateSite } from "./schema.ts";
import { resolveTheme } from "./theme.ts";
import { buildCss } from "./css.ts";
import { icon } from "./icons.ts";
import { FORM_JS } from "./client/form_js.ts";
import { BOOKING_JS } from "./client/booking_js.ts";
import type { Ctx } from "./sections/common.ts";
import { dataTxt, txt } from "./sections/common.ts";
import { BOOK_TYPES, NAV_TYPES, RENDERERS } from "./sections/index.ts";
import { cspFor, pixelAllowed, pixelLoader, pixelOf } from "./pixel.ts";

export { clean, escAttr, escHtml, escParagraphs, jsonAttr, safeImage, safeUrl } from "./escape.ts";

export const RENDERER_VERSION = "1.0.0";

/** Content-Security-Policy for every published page (contracts/section-schema.md). */
export const CSP = "default-src 'none'; style-src 'self'; script-src 'self' https://challenges.cloudflare.com; " +
  "frame-src https://challenges.cloudflare.com; img-src 'self' data:; connect-src 'self'; form-action 'self'; " +
  "base-uri 'none'; frame-ancestors 'none'";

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

/** Page budget (SC-002): HTML + CSS + JS of one page, before images. */
export const PAGE_BUDGET_BYTES = 150 * 1024;

export class InvalidSiteError extends Error {
  errors: SchemaError[];
  constructor(errors: SchemaError[]) {
    super("invalid_site");
    this.name = "InvalidSiteError";
    this.errors = errors;
  }
}

/** URL path of a page in a language, e.g. `/`, `/privacy/`, `/en/`, `/en/privacy/`. */
export function pagePath(slug: string, lang: string, def: string): string {
  return "/" + (lang === def ? "" : lang + "/") + (slug ? slug + "/" : "");
}

/** File of a page in a language, e.g. `index.html`, `en/privacy/index.html`. */
export function pageFile(slug: string, lang: string, def: string): string {
  return pagePath(slug, lang, def).slice(1) + "index.html";
}

function relTo(fromPath: string, toPath: string): string {
  const depth = fromPath.split("/").filter(Boolean).length;
  const r = "../".repeat(depth) + toPath.slice(1);
  return r === "" ? "./" : r;
}

function settingClasses(s: Section): string {
  const out: string[] = [];
  const st = s.settings ?? {};
  for (const [bp, b] of [["desktop", "d"], ["tablet", "t"], ["mobile", "m"]] as const) {
    const v = st[bp];
    if (!v) continue;
    if (v.hidden) out.push(`${b}-hide`);
    if (v.space) out.push(`${b}-sp-${v.space}`);
    if (v.text) out.push(`${b}-tx-${v.text}`);
    if (v.cols) out.push(`${b}-c-${v.cols}`);
    if (v.align) out.push(`${b}-al-${v.align}`);
  }
  return out.join(" ");
}

/** One section with its wrapper (`<section>` or the footer), or null when its renderer leaves it out. */
function sectionHtml(s: Section, c: Ctx, anchor: string): string | null {
  const r = RENDERERS[s.type];
  if (!r) return null;
  const inner = r(s, c, anchor);
  if (inner == null) return null;
  if (s.type === "footer") return `<footer class="${escAttr(("foot " + settingClasses(s)).trim())}">${inner}</footer>`;
  const cls = `sec s-${s.type}${s.type === "hero" ? " hero" : ""} ${settingClasses(s)}`.trim();
  return `<section id="${escAttr(anchor)}" class="${escAttr(cls)}">${inner}</section>`;
}

function cut(s: string, n: number): string {
  const one = s.replace(/\s+/g, " ").trim();
  const cps = [...one];
  return cps.length <= n ? one : cps.slice(0, n - 1).join("").trimEnd() + "…";
}

interface Shared {
  site: Site;
  pages: Page[];
  data: SiteData;
  langs: Language[];
  def: string;
  origin: string;
  opts: RenderOptions;
  css: string;
  /** The Meta Pixel in force for this render (never in a preview), US6. */
  px: { id: string; event: string } | null;
  /** Variant B slug → its page A slug (US6 A / B): B is not indexed and points its canonical at A. */
  variants: Record<string, string>;
}

function anchors(page: Page): Map<string, string> {
  const seen = new Set<string>();
  const out = new Map<string, string>();
  for (const s of page.draft.sections) {
    if (!seen.has(s.type)) {
      seen.add(s.type);
      out.set(s.id, s.type);
    } else out.set(s.id, "s-" + s.id);
  }
  return out;
}

function pageCtx(sh: Shared, page: Page, lang: Language, notFound: boolean) {
  const { site, data, def } = sh;
  const path = notFound ? "/" : pagePath(page.slug, lang.code, def);
  const abs = notFound; // the 404 page is served at any path: absolute links
  const href = (slug: string, l = lang.code) => {
    const to = pagePath(slug, l, def);
    return abs ? to : relTo(path, to);
  };
  const root = abs ? "/" : "../".repeat(path.split("/").filter(Boolean).length);
  const ui = uiFor(lang.code, def);
  // The first usable number wins: an odd clinic phone falls through to the next source instead of hiding the button.
  const phoneRaw = [data.phone, site.settings?.phone, ...data.branches.map((b) => b.phone)].find((p) => phoneText(p)) ?? null;
  const ids = anchors(page);
  // A "book" button goes to the booking section when there is one (it holds a request form too), else the form.
  const bookOn = (p: Page) => BOOK_TYPES.map((t) => p.draft.sections.find((s) => s.type === t)).find((s) => !!s);
  const formSec = bookOn(page);
  const home = sh.pages.find((p) => p.slug === "");
  const homeSec = home ? bookOn(home) : undefined;
  const c: Ctx = {
    site,
    data,
    page,
    pages: sh.pages,
    lang: lang.code,
    def,
    dir: lang.dir,
    langs: sh.langs,
    ui,
    theme: resolveTheme(site.theme, data),
    href,
    root,
    phone: phoneText(phoneRaw),
    tel: telUrl(phoneRaw),
    whatsapp: e164(data.whatsapp) ?? e164(site.settings?.whatsapp ?? null),
    pageCode: sh.opts.pageCodes?.[page.slug] && /^SP-[A-Z0-9]{4,10}$/.test(sh.opts.pageCodes[page.slug])
      ? sh.opts.pageCodes[page.slug]
      : null,
    preview: !!sh.opts.preview,
    report: sh.opts.reportUrl && safeUrl(sh.opts.reportUrl)
      ? safeUrl(sh.opts.reportUrl)!
      : `mailto:abuse@bondxtech.com?subject=${encodeURIComponent("Report " + site.subdomain)}`,
    minSeconds: sh.opts.minSeconds ?? 3,
    formAnchor: formSec && !notFound ? ids.get(formSec.id)! : null,
    formHref: (!formSec || notFound) && home && homeSec ? href("") + "#" + anchors(home).get(homeSec.id)! : null,
  };

  return { c, ids, path, root, ui, href, home, data, site, def };
}

function renderPage(sh: Shared, page: Page, lang: Language, notFound = false): string {
  const { c, ids, path, root, ui, href, home, data, site, def } = pageCtx(sh, page, lang, notFound);
  // Sections (a renderer returning null leaves its block out).
  const mainParts: string[] = [];
  const footParts: string[] = [];
  const nav: { href: string; label: string }[] = [];
  let hasForm = false;
  let hasBooking = false;
  if (notFound) {
    mainParts.push(
      `<section class="sec nf"><div class="wrap narrow"><h1>${escHtml(ui.notFound)}</h1><p>${escHtml(ui.notFoundText)}</p><p><a class="btn btn-p" href="${
        escAttr(href(""))
      }">${escHtml(ui.backHome)}</a></p></div></section>`,
    );
    const foot = home?.draft.sections.find((s) => s.type === "footer");
    if (foot) footParts.push(`<footer class="foot">${RENDERERS.footer(foot, c, "footer")}</footer>`);
  } else {
    for (const s of page.draft.sections) {
      const anchor = ids.get(s.id)!;
      const out = sectionHtml(s, c, anchor);
      if (out == null) continue;
      if (s.type === "footer") {
        footParts.push(out);
        continue;
      }
      if (s.type === "form" || s.type === "booking") hasForm = true;
      if (s.type === "booking") hasBooking = true;
      mainParts.push(out);
      if (NAV_TYPES.includes(s.type) && anchor === s.type) {
        const label = txt(c, s.content.title) || (s.type === "form" || s.type === "booking" ? ui.book : "");
        if (label) nav.push({ href: "#" + anchor, label: cut(label, 28) });
      }
    }
  }
  if (page.slug !== "" && !notFound) nav.unshift({ href: href(""), label: ui.home });
  const landing = page.kind === "landing" || c.theme.style === "landing";
  const showNav = !landing && nav.length > 0;

  // Head.
  const clinic = dataTxt(c, data.clinic.name);
  const ptitle = pick(page.title, lang.code, def).text.trim();
  const title = notFound ? `${ui.notFound} | ${clinic}` : page.slug === "" ? (ptitle && ptitle !== clinic ? `${clinic} | ${ptitle}` : clinic) : `${ptitle} | ${clinic}`;
  const descSrc = page.draft.sections.find((s) => s.type === "hero" && txt(c, s.content.subtitle)) ??
    page.draft.sections.find((s) => s.type === "text" && txt(c, s.content.body));
  const desc = descSrc ? cut(txt(c, descSrc.type === "hero" ? descSrc.content.subtitle : descSrc.content.body), 160) : "";
  const alternates = notFound ? "" : sh.langs.map((l) =>
    `<link rel="alternate" hreflang="${escAttr(l.code)}" href="${escAttr(sh.origin + pagePath(page.slug, l.code, def))}">`
  ).join("") +
    `<link rel="alternate" hreflang="x-default" href="${escAttr(sh.origin + pagePath(page.slug, def, def))}">`;
  const variantOf = notFound ? undefined : sh.variants[page.slug];
  const noindex = sh.opts.preview || notFound || variantOf !== undefined;
  const withPx = !!sh.px && !notFound && pixelAllowed(site.subdomain, page.slug) &&
    (variantOf === undefined || pixelAllowed(site.subdomain, variantOf));
  const canonical = sh.origin + (variantOf !== undefined ? pagePath(variantOf, lang.code, def) : path);
  const head = `<head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">` +
    `<meta http-equiv="Content-Security-Policy" content="${escAttr(cspFor(CSP_META, withPx))}">` +
    `<title>${escHtml(cut(title, 90))}</title>` +
    (desc ? `<meta name="description" content="${escAttr(desc)}">` : "") +
    (noindex ? `<meta name="robots" content="noindex, nofollow">` : "") +
    `<meta name="color-scheme" content="light dark"><meta name="theme-color" content="${escAttr(c.theme.palette.primary)}">` +
    (notFound ? "" : `<link rel="canonical" href="${escAttr(canonical)}">`) + (variantOf !== undefined ? "" : alternates) +
    `<meta property="og:type" content="website"><meta property="og:title" content="${escAttr(cut(title, 90))}">` +
    (desc ? `<meta property="og:description" content="${escAttr(desc)}">` : "") +
    `<link rel="icon" href="data:,"><link rel="stylesheet" href="${escAttr(root)}assets/site.css"></head>`;

  // Header.
  const logo = safeImage(data.clinic.logo_url);
  const initial = [...clinic.replace(/^\s*(عيادة|عيادات|مركز|مجمع|Clinic|The)\s+/i, "")][0] ?? "";
  const brand = `<a class="brand" href="${escAttr(href(""))}">${
    logo ? `<img src="${escAttr(logo)}" alt="" width="40" height="40">` : `<span class="mono" aria-hidden="true">${escHtml(initial.toUpperCase())}</span>`
  }<span class="brand-name">${escHtml(clinic)}</span></a>`;
  // At most five menu links (the first ones on the page) so the header stays on one line.
  const navLinks = nav.slice(0, 5).map((n) => `<a href="${escAttr(n.href)}">${escHtml(n.label)}</a>`).join("");
  const others = sh.langs.filter((l) => l.code !== lang.code);
  const switcher = others.length
    ? `<nav class="langs" aria-label="${escAttr(ui.language)}">${
      others.map((l, i) =>
        `<a href="${escAttr(href(notFound ? "" : page.slug, l.code))}" hreflang="${escAttr(l.code)}" lang="${escAttr(l.code)}" dir="${l.dir}">${
          i === 0 ? icon("globe") : ""
        }<span>${escHtml(l.name)}</span></a>`
      ).join("")
    }</nav>`
    : "";
  const call = c.tel && c.phone
    ? `<a class="btn btn-p btn-sm top-call" href="${escAttr(c.tel)}" aria-label="${escAttr(ui.call)}">${icon("phone")}<span class="num" dir="ltr">${
      escHtml(c.phone)
    }</span></a>`
    : "";
  const menu = showNav
    ? `<details class="menu"><summary aria-label="${escAttr(ui.menu)}">${icon("menu")}</summary><nav aria-label="${escAttr(ui.menu)}">${navLinks}</nav></details>`
    : "";
  const header = `<header class="top${showNav ? " has-nav" : ""}"><div class="wrap top-in">${brand}${
    showNav ? `<nav class="nav" aria-label="${escAttr(ui.menu)}">${navLinks}</nav>` : ""
  }<div class="top-end">${switcher}${call}${menu}</div></div></header>`;

  // Mobile action bar: call, WhatsApp, book.
  const dockItems: string[] = [];
  if (c.tel) dockItems.push(`<a class="btn btn-o" href="${escAttr(c.tel)}">${icon("phone")}<span>${escHtml(ui.dockCall)}</span></a>`);
  const wa = c.whatsapp ? waUrl(c.whatsapp, c.pageCode ?? undefined) : null;
  if (wa) dockItems.push(`<a class="btn btn-wa" href="${escAttr(wa)}" rel="noopener" target="_blank">${icon("whatsapp")}<span>${escHtml(ui.whatsapp)}</span></a>`);
  const book = c.formAnchor ? "#" + c.formAnchor : c.formHref;
  if (book && !notFound) dockItems.push(`<a class="btn btn-p" href="${escAttr(book)}">${icon("calendar")}<span>${escHtml(ui.dockBook)}</span></a>`);
  const dock = dockItems.length && !notFound ? `<nav class="dock" aria-label="${escAttr(ui.call)}">${dockItems.join("")}</nav>` : "";

  const bodyCls = `st-${c.theme.style} k-${page.kind}${dock ? " has-dock" : ""}`;
  return `<!doctype html><html lang="${escAttr(lang.code)}" dir="${lang.dir}">${head}<body class="${escAttr(bodyCls)}">` +
    `<a class="skip" href="#main">${escHtml(ui.skip)}</a>${header}<main id="main">${mainParts.join("")}</main>${footParts.join("")}${dock}` +
    (hasForm ? `<script src="${escAttr(root)}assets/form.js" defer></script>` : "") +
    (hasBooking ? `<script src="${escAttr(root)}assets/booking.js" defer></script>` : "") +
    (withPx ? `<script src="${escAttr(root)}assets/px.js" defer></script>` : "") +
    `</body></html>\n`;
}

/**
 * Renders every page in every language of the site.
 * Throws `InvalidSiteError` when the site or a page fails `validateSite`.
 */
export function render(siteIn: Site, pagesIn: Page[], dataIn: SiteData, opts: RenderOptions = {}): OutputFile[] {
  const known = opts.languages ?? DEFAULT_LANGUAGES;
  const v = validateSite(siteIn, pagesIn, known);
  if (!v.ok) throw new InvalidSiteError(v.errors);
  const sh = shared(siteIn, pagesIn, dataIn, opts, known);
  const { site, pages, langs, def, origin } = sh;
  const files: OutputFile[] = [];
  for (const lang of langs) {
    for (const page of pages) {
      files.push({ path: pageFile(page.slug, lang.code, def), type: CONTENT_TYPES.html, body: renderPage(sh, page, lang) });
    }
    const home = pages.find((p) => p.slug === "")!;
    files.push({
      path: (lang.code === def ? "" : lang.code + "/") + "404.html",
      type: CONTENT_TYPES.html,
      body: renderPage(sh, home, lang, true),
    });
  }
  files.push({ path: "assets/site.css", type: CONTENT_TYPES.css, body: sh.css });
  if (sh.px && pages.some((p) => pixelAllowed(site.subdomain, p.slug))) {
    files.push({ path: "assets/px.js", type: CONTENT_TYPES.js, body: pixelLoader(sh.px) });
  }
  if (pages.some((p) => p.draft.sections.some((s) => s.type === "form" || s.type === "booking"))) {
    files.push({ path: "assets/form.js", type: CONTENT_TYPES.js, body: FORM_JS });
  }
  if (pages.some((p) => p.draft.sections.some((s) => s.type === "booking"))) {
    files.push({ path: "assets/booking.js", type: CONTENT_TYPES.js, body: BOOKING_JS });
  }
  files.push({
    path: "robots.txt",
    type: CONTENT_TYPES.txt,
    body: opts.preview ? "User-agent: *\nDisallow: /\n" : `User-agent: *\nAllow: /\nSitemap: ${origin}/sitemap.xml\n`,
  });
  files.push({ path: "sitemap.xml", type: CONTENT_TYPES.xml, body: sitemap(sh) });
  return files;
}

function shared(siteIn: Site, pagesIn: Page[], dataIn: SiteData, opts: RenderOptions, known: Language[]): Shared {
  // Only what the renderer reads: the rows of `site_publish_begin` carry more columns.
  const site = pickSite(siteIn);
  const pages = pagesIn.map(pickPage);
  const data = normaliseData(dataIn);
  // A clinic without a usable name still gets a header and a title: its subdomain.
  if (!Object.keys(data.clinic.name).length) data.clinic.name = { [siteIn.default_lang]: siteIn.subdomain };
  const def = site.default_lang;
  const langs = [def, ...site.extra_langs].map((code) => known.find((l) => l.code === code)!);
  const sub = site.subdomain;
  const origin = (opts.origin && safeUrl(opts.origin)?.replace(/\/+$/, "")) || `https://${sub}.${opts.rootDomain ?? "bondxtech.com"}`;
  const sh: Shared = {
    site,
    pages,
    data,
    langs,
    def,
    origin,
    opts,
    css: buildCss(resolveTheme(site.theme, data)),
    px: opts.preview ? null : pixelOf(opts.pixel),
    variants: variantMap(opts.variants, pages),
  };
  return sh;
}

// ---------------------------------------------------------------------------------------------------- editor preview
/**
 * Editor preview (phase 2): the same section HTML the published page holds, without validating first (a draft being
 * typed may be invalid for a moment; every text is still escaped). A section that throws or renders nothing gives
 * `html: null`. `bodyClass`, `lang` and `dir` are what the page's `<body>` / `<html>` carry; `css` is `assets/site.css`.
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

export function previewSections(siteIn: Site, pagesIn: Page[], dataIn: SiteData, slug: string, langCode: string,
  opts: RenderOptions = {}): SectionPreview {
  const known = opts.languages ?? DEFAULT_LANGUAGES;
  const siteFixed = { ...siteIn, extra_langs: langsFor(siteIn, known).slice(1).map((l) => l.code) };
  const sh = shared(siteFixed, pagesIn, dataIn, { ...opts, preview: true }, langsFor(siteIn, known));
  const page = sh.pages.find((p) => p.slug === slug) ?? sh.pages[0];
  const lang = sh.langs.find((l) => l.code === langCode) ?? sh.langs[0];
  const { c, ids } = pageCtx(sh, page, lang, false);
  const sections = page.draft.sections.map((s) => {
    try {
      return { id: s.id, html: sectionHtml(s, c, ids.get(s.id)!) };
    } catch {
      return { id: s.id, html: null };
    }
  });
  return { css: sh.css, bodyClass: `st-${c.theme.style} k-${page.kind}`, lang: lang.code, dir: lang.dir, sections };
}

/** One whole page as the visitor gets it (header, menu, dock), for the editor's preview frame. Not validated. */
export function previewPage(siteIn: Site, pagesIn: Page[], dataIn: SiteData, slug: string, langCode: string,
  opts: RenderOptions = {}): { html: string; css: string } {
  const known = opts.languages ?? DEFAULT_LANGUAGES;
  const siteFixed = { ...siteIn, extra_langs: langsFor(siteIn, known).slice(1).map((l) => l.code) };
  const sh = shared(siteFixed, pagesIn, dataIn, { ...opts, preview: true }, langsFor(siteIn, known));
  const page = sh.pages.find((p) => p.slug === slug) ?? sh.pages[0];
  const lang = sh.langs.find((l) => l.code === langCode) ?? sh.langs[0];
  return { html: renderPage(sh, page, lang), css: sh.css };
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

function sitemap(sh: Shared): string {
  const urls = sh.pages.filter((p) => !(p.slug in sh.variants)).flatMap((p) =>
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
  const st = s.settings && typeof s.settings === "object" ? s.settings : {};
  return {
    subdomain: s.subdomain,
    default_lang: s.default_lang,
    extra_langs: s.extra_langs,
    theme: s.theme && typeof s.theme === "object" ? s.theme : undefined,
    settings: {
      show_prices: st.show_prices === true,
      phone: typeof st.phone === "string" ? st.phone : null,
      whatsapp: typeof st.whatsapp === "string" ? st.whatsapp : null,
    },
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
    title: textOrNull(x.title, 40),
    specialty: textOrNull(x.specialty),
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
  };
}
