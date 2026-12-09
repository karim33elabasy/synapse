// Renderer v2 (spec 025): a builder v2 page tree → clean semantic HTML that links the site stylesheet and the page's
// own generated stylesheet (style.ts), with no inline style or script. Widgets render from the clinic data snapshot
// with the v1 section renderers (same markup inside), elements are new. Every text is escaped (escape.ts), every link
// goes through links.ts, every image through MEDIA_PATH, every frame through the EMBEDS allow-list as a click-to-load
// facade. Pure: same input → same bytes.

import type { I18n, Language, MediaSizes, Page, RenderOptions, Section, Site, SiteData } from "./types.ts";
import { sizesAttr, sizesOf, srcsetOf } from "./sizes.ts";
import type { Node, PageDraftV2 } from "./catalog.ts";
import { EMBEDS, LAYOUTS, NODES } from "./catalog.ts";
import type { Ui } from "./i18n.ts";
import { pick, uiFor } from "./i18n.ts";
import { e164, escAttr, escHtml, phoneShow, phoneText, safeImage, safeUrl, telUrl, waUrl } from "./escape.ts";
import type { ResolvedTheme } from "./theme.ts";
import { resolveTheme } from "./theme.ts";
import { icon } from "./icons.ts";
import type { Ctx } from "./sections/common.ts";
import { bookHref, dataHtml, dataTxt, expand, html as textHtml, txt } from "./sections/common.ts";
import { RENDERERS } from "./sections/index.ts";
import { formatDate } from "./sections/offer.ts";
import { initial } from "./sections/doctors.ts";
import { monogram } from "./monogram.ts";
import { hoursRows, mapUrl } from "./sections/hours.ts";
import { formatPrice } from "./sections/services.ts";
import { richEscape, richHtml, richPlain } from "./rich.ts";
import { parseLink } from "./links.ts";
import { isImagePath } from "./schema.ts";
import { SAMPLES, sampleOf } from "./samples.ts";
import { Sheet } from "./style.ts";
import { cspFor, pixelAllowed } from "./pixel.ts";
import { CODE_SANDBOX, codeFile } from "./code.ts";
import { EMBED_SANDBOX, embedHost, embedParts, hostKey, keyHost } from "./embed.ts";
import { WIDGETS3, headerHtml as header3, waFor } from "./widgets3.ts";
import { plateHtml } from "./plates.ts";
import type { PlateKind } from "./themes/index.ts";
import type { Stock } from "./stock.ts";
import { isStock, STOCK_HOST, stocksIn, stockSrcset, stockUrl } from "./stock.ts";
import { dataStocks, doctorPhoto, focalCls } from "./proof.ts";
import { setIconWeight } from "./icons.ts";
import { digits } from "./sections/common.ts";
import type { Honesty, Marks } from "./honesty.ts";
import { equipmentOf, EX_LABEL, factLabel, HINT_LABEL, pageDoctors, promiseLabel, REQ_LABEL } from "./honesty.ts";

// ------------------------------------------------------------------------------------------------ paths
export function pagePath(slug: string, lang: string, def: string): string {
  return "/" + (lang === def ? "" : lang + "/") + (slug ? slug + "/" : "");
}
export function relTo(fromPath: string, toPath: string): string {
  const depth = fromPath.split("/").filter(Boolean).length;
  const r = "../".repeat(depth) + toPath.slice(1);
  return r === "" ? "./" : r;
}
export function cut(s: string, n: number): string {
  const one = s.replace(/\s+/g, " ").trim();
  const cps = [...one];
  return cps.length <= n ? one : cps.slice(0, n - 1).join("").trimEnd() + "…";
}
/** The page's own stylesheet (generated classes): `assets/pg.css` for home, `assets/pg-<slug>.css` otherwise. */
export const pageCssFile = (slug: string) => `assets/pg${slug ? "-" + slug : ""}.css`;

// ------------------------------------------------------------------------------------------------ shared state
export interface PageV2 extends Omit<Page, "draft"> {
  draft: PageDraftV2;
}
export interface Shared2 {
  site: Site;
  pages: PageV2[];
  data: SiteData;
  langs: Language[];
  def: string;
  origin: string;
  opts: RenderOptions;
  theme: ResolvedTheme;
  /** `assets/site.css`. */
  css: string;
  /** Page slug → its generated stylesheet (may be empty). */
  pageCss: Map<string, string>;
  /** Node ids that carry a generated class, per page slug (`""` holds the site header / footer too). */
  styled: Map<string, Set<string>>;
  px: { id: string; event: string } | null;
  variants: Record<string, string>;
  /** The home page's header and footer (the site's global blocks). */
  header: Node | null;
  footer: Node | null;
  /** Custom code: null when the platform switched it off for this site (elements render nothing). */
  code: { base: string; origin: string } | null;
  /** The honesty layer of this render (honesty.ts). */
  honesty: Honesty;
}

/** Content-Security-Policy base (no frames but Turnstile; fonts from our origin). */
export const CSP2 = "default-src 'none'; style-src 'self'; script-src 'self' https://challenges.cloudflare.com; " +
  "frame-src https://challenges.cloudflare.com; img-src 'self' data:; font-src 'self'; connect-src 'self'; form-action 'self'; " +
  "base-uri 'none'; frame-ancestors 'none'";

/** Spec 030: Google Analytics 4 hosts (the measurement id is set by the owner in the editor's settings). */
export const GA_HOSTS = { script: "https://www.googletagmanager.com", connect: "https://www.google-analytics.com https://*.google-analytics.com https://*.analytics.google.com https://*.googletagmanager.com" } as const;
export const GA4_ID = /^G-[A-Z0-9]{4,16}$/;
/** The site's Google Analytics id (the home page's settings), or null. Never on a preview. */
export function ga4Of(sh: { pages: { slug: string; draft: PageDraftV2 }[]; opts: RenderOptions }): string | null {
  const v = sh.pages.find((p) => p.slug === "")?.draft.page?.ga4;
  return !sh.opts.preview && !sh.opts.editor && typeof v === "string" && GA4_ID.test(v) ? v : null;
}
/** `assets/an.js`: Google's tag without an inline snippet (the page's CSP allows only files). */
export function gaLoader(id: string): string {
  return `(function(){var id=${JSON.stringify(id)};if(!/^G-[A-Z0-9]{4,16}$/.test(id))return;window.dataLayer=window.dataLayer||[];` +
    `function gtag(){dataLayer.push(arguments)}window.gtag=gtag;gtag("js",new Date());gtag("config",id);` +
    `var s=document.createElement("script");s.async=!0;s.src="${GA_HOSTS.script}/gtag/js?id="+encodeURIComponent(id);document.head.appendChild(s);})();\n`;
}

/** A page's policy: the base, plus the allow-listed frame hosts its embeds use, plus Meta's hosts with a pixel. */
export function pageCsp(base: string, frames: Iterable<string>, pixel: boolean, codeOrigin?: string | null): string {
  const keys = [...frames];
  const hosts = [...new Set(keys.map((k) => k === "code" ? codeOrigin ?? null : keyHost(k) ? "https://" + keyHost(k) : (EMBEDS as Record<string, { host: string }>)[k]?.host).filter((h): h is string => !!h))].sort();
  let out = hosts.length ? base.replace("frame-src https://challenges.cloudflare.com", `frame-src https://challenges.cloudflare.com ${hosts.join(" ")}`) : base;
  // Spec 026: hotlinked Unsplash starter photos, only on pages that show one (key `unsplash` in the page's `frames`).
  if (keys.includes("unsplash")) out = out.replace("img-src 'self' data:", `img-src 'self' data: ${STOCK_HOST}`);
  // Spec 030: Google Analytics 4 (key `ga`): the tag from Google's host, hits to its collection hosts.
  if (keys.includes("ga")) {
    out = out.replace("script-src 'self'", `script-src 'self' ${GA_HOSTS.script}`)
      .replace("img-src 'self'", `img-src 'self' ${GA_HOSTS.connect}`)
      .replace("connect-src 'self'", `connect-src 'self' ${GA_HOSTS.connect}`);
  }
  return cspFor(out, pixel);
}

/** Every node of a page in document order (header, sections, footer of the site when given). */
function* nodesOf(list: (Node | null | undefined)[]): Generator<Node> {
  for (const n of list) {
    if (!n) continue;
    yield n;
    yield* nodesOf(n.children ?? []);
  }
}

/** What a page needs: scripts, frames (CSP), and the first booking / form section's anchor. */
export function pageNeeds(sh: Shared2, page: PageV2): { form: boolean; booking: boolean; ui: boolean; frames: Set<string>; dataDoctors: boolean; dataBranches: boolean } {
  const out = { form: false, booking: false, ui: false, frames: new Set<string>(), dataDoctors: false, dataBranches: false };
  const chrome = chromeOf(page);
  for (const n of nodesOf([chrome === "none" ? null : sh.header, ...page.draft.sections, chrome === "none" ? null : sh.footer])) {
    const d = NODES[n.type];
    if (!d) continue;
    if (d.script?.includes("form")) out.form = true;
    if (d.script?.includes("booking")) out.booking = true;
    if (d.script?.includes("ui")) {
      // Only what actually moves needs the script: counting numbers, an offer's countdown.
      const p = n.props ?? {};
      const quiet = (n.type === "counter" || n.type === "stats") ? p.animate !== true : n.type === "offer" ? p.countdown !== true : false;
      if (!quiet) out.ui = true;
    }
    if (n.style?.anim && n.style.anim !== "none") out.ui = true;
    // Spec 026: carousels with arrows, the before / after slider and service tabs need the small ui script.
    const p = n.props ?? {};
    if ((n.type === "doctors" && p.variant === "carousel") || (n.type === "before_after" && p.variant === "slider") || (n.type === "services" && p.variant === "tabs")) out.ui = true;
    if (stocksIn([p, n.style ?? null]).length) out.frames.add("unsplash");
    // Spec 026 gaps: doctor portraits and branch photos may be starter photos from the data; the doctors cards and
    // the «أقرب ميعاد» callout fill their next free slot from the booking API (ui.js).
    if (n.type === "doctors" || (n.type === "image" && p.source === "doctor")) out.dataDoctors = true;
    if (n.type === "image" && p.source === "doctor" && dataStocks(sh, { doctors: true, branches: false }).length) out.frames.add("unsplash");
    if (n.type === "branches") out.dataBranches = true;
    if (n.type === "doctors" && dataStocks(sh, { doctors: true, branches: false }).length) out.frames.add("unsplash");
    if (n.type === "branches" && dataStocks(sh, { doctors: false, branches: true }).length) out.frames.add("unsplash");
    if (n.type === "doctors" || (n.type === "callout" && liveCallout(p))) out.ui = true;
    // Scroll fix S2: a header with a menu needs ui.js, which closes the phone menu sheet on a link, Esc, an outside
    // tap or a hash change (a minimal-chrome page has no menu).
    if (n.type === "header" && chrome === "full" && p.menu !== "none") out.ui = true;
    if (n.type === "embed") {
      const h = embedHost(p.url);
      if (h) out.frames.add(hostKey(h));
    }
    for (const f of d.frames ?? []) {
      if (n.type === "code" && !sh.code) continue;
      if (n.type === "video") out.frames.add(n.props?.provider === "vimeo" ? "vimeo" : "youtube");
      else if (n.type === "branches" && n.props?.map === false) continue;
      else out.frames.add(f);
    }
  }
  return out;
}

/** A callout whose value is the next free slot: set explicitly (`live: "next"`) or labelled so («أقرب ميعاد»). */
function liveCallout(p: Record<string, unknown>): boolean {
  if (p.live === "next") return true;
  const l = p.label && typeof p.label === "object" ? Object.values(p.label as Record<string, unknown>).join(" ") : "";
  return /أقرب ميعاد|أقرب موعد|next free|next available/i.test(l);
}

const uniqStocks = (xs: Stock[]): Stock[] => xs.filter((x, i) => xs.findIndex((y) => y.id === x.id) === i);

export function chromeOf(page: PageV2): "full" | "minimal" | "none" {
  const c = page.draft.page?.chrome;
  return c === "full" || c === "minimal" || c === "none" ? c : page.kind === "landing" ? "minimal" : "full";
}

/** Compiles the generated stylesheets: site header / footer go into site.css, every page gets its own file. */
export function compileSheets(sh: Pick<Shared2, "pages" | "header" | "footer">, media?: MediaSizes): { chrome: string; pages: Map<string, string>; styled: Map<string, Set<string>> } {
  const chrome = new Sheet(media);
  if (sh.header) chrome.tree(sh.header);
  if (sh.footer) chrome.tree(sh.footer);
  const pages = new Map<string, string>();
  const styled = new Map<string, Set<string>>();
  for (const p of sh.pages) {
    const s = new Sheet(media);
    for (const n of p.draft.sections) s.tree(n);
    pages.set(p.slug, s.css());
    styled.set(p.slug, new Set([...s.styled, ...chrome.styled]));
  }
  return { chrome: chrome.css(), pages, styled };
}

// ------------------------------------------------------------------------------------------------ render context
export interface R {
  c: Ctx;
  sh: Shared2;
  page: PageV2;
  styled: Set<string>;
  /** First section of the page (images there load eagerly). */
  first: string | null;
  /** The first picture of the first section was written (it alone gets `fetchpriority="high"`). */
  hero?: boolean;
  /** Share of the content width the column being rendered takes on desktop (for `sizes`). */
  frac?: number;
  /** Section id → its anchor. */
  anchors: Map<string, string>;
  /** Page slug the code files of the section being rendered belong to (`""` for the site header / footer). */
  codeSlug?: string;
  /** Rendering the 404 page (links are absolute). */
  notFound?: boolean;
  /** The section being rendered: content lost on publish, something substantive shown, an h1 shown. */
  sec?: { lost: boolean; solid: boolean; h1: boolean };
  /** Proof values already on this page (once per page; not in the editor canvas, which renders sections apart). */
  seen?: Set<string>;
  /** Fix round 2: the section anchors the published page holds (menus drop links to the others). */
  shown?: Set<string>;
}

/** Once per page: true the first time a proof value (`rating`, `years`, `doctors`…) is shown on the page. */
export function firstShow(r: R, key: string): boolean {
  if (!r.seen) return true;
  if (r.seen.has(key)) return false;
  r.seen.add(key);
  return true;
}
/** Whether a proof value would still show (without claiming it). */
export const notShown = (r: R, key: string) => !r.seen?.has(key);

function anchorOf(n: Node): string {
  const a = n.props?.anchor;
  return typeof a === "string" && /^[a-z][a-z0-9-]{0,30}$/.test(a) ? a : `s-${n.id}`;
}

/** The anchor of the first section holding a booking widget, else one holding a form (BOOK_TYPES order). */
function bookAnchor(p: PageV2): string | null {
  for (const t of ["booking", "form"]) {
    for (const s of p.draft.sections) {
      for (const n of nodesOf([s])) if (n.type === t) return anchorOf(s);
    }
  }
  return null;
}

export function makeCtx(sh: Shared2, page: PageV2, lang: Language, notFound: boolean): { c: Ctx; path: string; root: string; ui: Ui; href: (slug: string, l?: string) => string } {
  const { site, data, def } = sh;
  const path = notFound ? "/" : pagePath(page.slug, lang.code, def);
  const abs = notFound;
  const href = (slug: string, l = lang.code) => {
    const to = pagePath(slug, l, def);
    return abs ? to : relTo(path, to);
  };
  const root = abs ? "/" : "../".repeat(path.split("/").filter(Boolean).length);
  const ui = uiFor(lang.code, def);
  const phoneRaw = [data.phone, site.settings?.phone, ...data.branches.map((b) => b.phone)].find((p) => phoneText(p)) ?? null;
  const here = notFound ? null : bookAnchor(page);
  const home = sh.pages.find((p) => p.slug === "");
  const homeBook = home ? bookAnchor(home) : null;
  const c: Ctx = {
    site, data, page: page as unknown as Page, pages: sh.pages as unknown as Page[], lang: lang.code, def, dir: lang.dir, langs: sh.langs, ui,
    theme: sh.theme, href, root,
    phone: phoneShow(phoneRaw), tel: telUrl(phoneRaw),
    whatsapp: e164(data.whatsapp) ?? e164(site.settings?.whatsapp ?? null),
    pageCode: sh.opts.pageCodes?.[page.slug] && /^SP-[A-Z0-9]{4,10}$/.test(sh.opts.pageCodes[page.slug]) ? sh.opts.pageCodes[page.slug] : null,
    preview: !!sh.opts.preview,
    report: sh.opts.reportUrl && safeUrl(sh.opts.reportUrl) ? safeUrl(sh.opts.reportUrl)! : `mailto:abuse@bondxtech.com?subject=${encodeURIComponent("Report " + site.subdomain)}`,
    minSeconds: sh.opts.minSeconds ?? 3,
    formAnchor: here,
    formHref: !here && home && homeBook ? href("") + "#" + homeBook : null,
  };
  return { c, path, root, ui, href };
}

// ------------------------------------------------------------------------------------------------ helpers
const PLAIN = (m: unknown) => m;
/** Rich text of a field in the page language: tokens expanded (escaped as markup), parsed, links resolved. */
export function richOut(r: R, map: unknown): string {
  const p = pick(map as I18n, r.c.lang, r.c.def);
  const s = p.text.trim();
  if (!s) return "";
  const expanded = s.includes("{") ? s.replace(/\{(clinic|phone|branch|doctor)\}/g, (m) => richEscape(expand(r.c, m))) : s;
  const body = richHtml(expanded, (l) => linkOf(r, l));
  return p.lang !== r.c.lang ? `<div lang="${escAttr(p.lang)}" dir="${langDir(r, p.lang)}">${body}</div>` : body;
}
const langDir = (r: R, code: string) => r.c.langs.find((l) => l.code === code)?.dir ?? (code === "ar" ? "rtl" : "ltr");

/** A link → `{href, ext}` for this page, or null when it leads nowhere here (an action the clinic cannot take). */
export function linkOf(r: R, raw: unknown): { href: string; ext: boolean } | null {
  const l = parseLink(raw);
  if (!l) return null;
  const c = r.c;
  switch (l.kind) {
    case "url":
      return { href: l.url, ext: l.url.startsWith("https://") };
    case "anchor":
      return { href: "#" + l.anchor, ext: false };
    case "page": {
      if (!r.sh.pages.some((p) => p.slug === l.slug)) return null;
      const base = l.slug === r.page.slug && l.anchor ? "" : c.href(l.slug);
      return { href: base + (l.anchor ? "#" + l.anchor : ""), ext: false };
    }
    case "action": {
      if (l.action === "@book") {
        const h = bookHref(c);
        return h ? { href: h, ext: false } : null;
      }
      if (l.action === "@call") return c.tel ? { href: c.tel, ext: false } : null;
      if (l.action === "@whatsapp") {
        const u = c.whatsapp ? waUrl(c.whatsapp, c.pageCode ?? undefined) : null;
        return u ? { href: u, ext: true } : null;
      }
      const br = c.data.branches.find((b) => mapUrl(b, c));
      const u = br ? mapUrl(br, c) : null;
      return u ? { href: u, ext: true } : null;
    }
  }
}

export function classes(r: R, n: Node, base: string): string {
  const out = [base];
  // The editor canvas (opts.editor) marks every node so it can be hit-tested and outlined by `.i-<id>`.
  if (r.styled.has(n.id) || r.sh.opts.editor) out.push(`i-${n.id}`);
  const st = n.style;
  if (st?.anim && st.anim !== "none") out.push("an", `an-${st.anim}`);
  for (const k of st?.cls ?? []) out.push(k);
  return out.join(" ");
}

const ACTION_ICON: Record<string, string> = { "@call": "phone", "@whatsapp": "whatsapp", "@book": "calendar", "@map": "pin" };
const VARIANT: Record<string, string> = { primary: "btn-p", secondary: "btn-s", outline: "btn-o", ghost: "btn-g", white: "btn-w", whatsapp: "btn-wa", whatsapp_fill: "btn-wa btn-waf", link: "btn-l" };

function defaultLabel(ui: Ui, action: string): string {
  return action === "@call" ? ui.call : action === "@whatsapp" ? ui.whatsapp : action === "@map" ? ui.directions : ui.book;
}

/** One button; `forceAction` replaces the link (fallback), with the action's default label. */
export function buttonHtml(r: R, b: Record<string, unknown>, forceAction?: string, full = false): string {
  const link = forceAction ?? b.link;
  const to = linkOf(r, link);
  if (!to) return "";
  const action = typeof link === "string" && link.startsWith("@") ? link : null;
  const label = (!forceAction && txt(r.c, b.label)) || (action ? defaultLabel(r.c.ui, action) : "");
  if (!label) return "";
  const variant = action === "@whatsapp" && (b.variant === undefined || b.variant === "primary") ? "btn-wa" : VARIANT[String(b.variant)] ?? "btn-p";
  const size = b.size === "lg" ? " btn-lg" : b.size === "sm" ? " btn-sm" : "";
  const ic = forceAction ? icon(ACTION_ICON[forceAction]) : typeof b.icon === "string" ? icon(b.icon) : action ? icon(ACTION_ICON[action]) : "";
  return `<a class="btn ${variant}${size}${full || b.full === true ? " btn-block" : ""}" href="${escAttr(to.href)}"${to.ext ? ' rel="noopener" target="_blank"' : ""}>${ic}<span>${escHtml(label)}</span></a>`;
}

/** A group of buttons with the v1 fallback rule: an action the clinic cannot take falls back to the next one. */
export function buttonsHtml(r: R, items: Record<string, unknown>[], fallback: boolean): string {
  const used = new Set<string>();
  const out: string[] = [];
  for (const b of items) {
    const link = typeof b.link === "string" ? b.link : "";
    // Fix round 5 (CRITIQUE5 P2): a button to the page it sits on («كل الأطباء» on the doctors page) is left out.
    if (/^\/[^#?]*$/.test(link) && link.replace(/^\/+|\/+$/g, "") === r.page.slug) continue;
    let h = linkOf(r, link) && !used.has(link) ? buttonHtml(r, b) : "";
    if (h) used.add(link);
    if (!h && fallback && link.startsWith("@")) {
      for (const alt of ["@book", "@call", "@whatsapp"]) {
        if (alt === link || used.has(alt)) continue;
        h = buttonHtml(r, b, alt);
        if (h) {
          used.add(alt);
          break;
        }
      }
    }
    if (h) out.push(h);
  }
  return out.join("");
}

/**
 * A picture: real width / height when the site knows them (no layout shift), `srcset` / `sizes` from its pre-sized
 * copies (T303), lazy loading except in the first section, and `fetchpriority="high"` on the first picture of the
 * page only (the hero's LCP image).
 */
export function imgTag(r: R, src: string, alt: string, w: number, h: number, eager: boolean, cls = "", frac?: number): string {
  const known = sizesOf(src, r.sh.opts.media) ?? SAMPLES[sampleOf(src) ?? ""];
  if (known) {
    // Keep the element's box ratio when the author set one; otherwise use the picture's own size.
    w = known.w;
    h = known.h;
  }
  const set = srcsetOf(src, r.sh.opts.media);
  const sizes = set ? ` srcset="${escAttr(set)}" sizes="${sizesAttr(frac ?? r.frac ?? 1)}"` : "";
  let load = ' loading="lazy"';
  if (eager) {
    load = r.hero ? "" : ' fetchpriority="high"';
    r.hero = true;
  }
  return `<img${cls ? ` class="${cls}"` : ""} src="${escAttr(src)}"${sizes} alt="${escAttr(alt)}" width="${w}" height="${h}"${load} decoding="async">`;
}
/** A hotlinked Unsplash starter photo (spec 026): `srcset` from Unsplash's size params, its real ratio, lazy except the
 * hero's. `ratio` crops it (the frame's aspect) so width / height match what is shown. */
export function stockImg(r: R, st: Stock, alt: string, eager: boolean, frac?: number, ratio?: [number, number], cls = ""): string {
  const w = 1600;
  const h = ratio ? Math.round((w * ratio[1]) / ratio[0]) : st.w && st.h ? Math.round((w * st.h) / st.w) : 1067;
  let load = ' loading="lazy"';
  if (eager) {
    load = r.hero ? "" : ' fetchpriority="high"';
    r.hero = true;
  }
  return `<img${cls ? ` class="${cls}"` : ""} src="${escAttr(stockUrl(st, 960, ratio))}" srcset="${escAttr(stockSrcset(st, ratio))}" sizes="${sizesAttr(frac ?? r.frac ?? 1)}" alt="${escAttr(alt)}" width="${w}" height="${h}"${load} decoding="async" referrerpolicy="no-referrer">`;
}
const RATIO = (v: unknown): [number, number] | undefined => {
  const m = typeof v === "string" ? /^(\d{1,2}):(\d{1,2})$/.exec(v) : null;
  return m ? [Number(m[1]), Number(m[2])] : undefined;
};
/** The aspect a node's style sets (desktop first), for cropping stock photos to the frame. */
const styleRatio = (n: Node) => RATIO(n.style?.desktop?.ar) ?? RATIO(n.style?.phone?.ar);
/** Heading text with the design language's two marks: `{accent:word}` (the one accent word) and `**bold**` (the second
 * weight of a two-weight display line); ` | ` is a line break (headings are one-line fields). Everything else is escaped. */
function headingHtml(c: Ctx, map: unknown): string {
  const h = textHtml(c, map);
  if (!h) return "";
  return h.replace(/\{(?:primary|accent):([^{}]{1,80})\}/g, '<em class="acc">$1</em>').replace(/\*\*([^*]{1,120})\*\*/g, "<b>$1</b>").replace(/\s*\|\s*/g, "<br>");
}
/** A picture of the site. Spec 025 platform samples (cartoon illustrations) count as empty: the slot shows an art plate. */
const media = (v: unknown): string | null => (isImagePath(v) && !sampleOf(v) ? v : null);
const int = (v: unknown, d: number) => (typeof v === "number" && Number.isInteger(v) ? v : d);
const v1Section = (n: Node, type: string): Section & { v2: true } => ({ id: n.id, type, version: 1, content: (n.props ?? {}) as Record<string, unknown>, v2: true });
const head2 = (r: R, title: unknown, intro: unknown, fallback = "") => {
  const t = textHtml(r.c, title, fallback);
  const i = txt(r.c, intro);
  if (!t && !i) return "";
  return `<div class="head">${t ? `<h2>${t}</h2>` : ""}${i ? `<div class="intro"><p>${escHtml(i)}</p></div>` : ""}</div>`;
};

/** Editor canvas only: which prop (path) an element's text comes from, for inline editing of cards, lists, FAQ, tabs. */
const ef = (r: R, path: string) => (r.sh.opts.editor ? ` data-ed-f="${path}"` : "");

// ------------------------------------------------------------------------------------------------ elements
type El = (r: R, n: Node, eager: boolean) => string | null;
export const P = (n: Node) => (n.props ?? {}) as Record<string, unknown>;

const ELEMENTS: Record<string, El> = {
  heading: (r, n) => {
    const t = headingHtml(r.c, P(n).text);
    if (!t) return null;
    const lv = ["h1", "h2", "h3", "h4"].includes(String(P(n).level)) ? String(P(n).level) : "h2";
    return `<${lv} class="${classes(r, n, `e e-heading lv-${lv}`)}">${t}</${lv}>`;
  },
  eyebrow: (r, n) => {
    const t = textHtml(r.c, P(n).text);
    if (!t) return null;
    const num = typeof P(n).number === "number" && Number.isInteger(P(n).number) && (P(n).number as number) > 0 ? digits(r.c, String(P(n).number).padStart(2, "0")) : "";
    // An offer pill (Noir mockup): a short filled tag («عرض ديسمبر») and the line, in one hairline capsule above the H1.
    // Fix round (critique P0-4): the offer pill («عرض ديسمبر», «لفترة محدودة») only when the site has an owner offer
    // with an end date; badged in the editor until then.
    const tagClaim = r.sh.honesty.facts.has("offer") || r.sh.honesty.examples !== "hide";
    const tag = num || !tagClaim ? "" : txt(r.c, P(n).tag);
    if (tag) return `<p class="${classes(r, n, "e eb tagged")}"><span class="tag">${escHtml(tag)}</span><span>${t}</span></p>`;
    return `<p class="${classes(r, n, `e eb${num ? " num" : ""}`)}">${num ? `<span class="n">${escHtml(num)}</span><span aria-hidden="true">—</span>` : ""}<span>${t}</span></p>`;
  },
  callout: (r, n) => {
    const p = P(n);
    const l = txt(r.c, p.label), v = txt(r.c, p.value), sub = txt(r.c, p.sub);
    if (!l && !v) return null;
    // Spec 026 gaps: «أقرب ميعاد» is live — ui.js swaps the value for the clinic's real next free slot (any doctor);
    // the written value stays when booking is off or nothing is free.
    const live = liveCallout(p) ? ` data-next="any"` : "";
    return `<div class="${classes(r, n, "e e-callout")}"${live}>${l ? `<span class="k${p.dot === true ? " dot" : ""}">${escHtml(l)}</span>` : ""}${v || live ? `<span class="v">${p.stars === true ? '<span class="stars" aria-hidden="true">★★★★★</span> ' : ""}<span class="nv">${escHtml(digits(r.c, v))}</span></span>` : ""}${sub ? `<span class="s">${escHtml(sub)}</span>` : ""}</div>`;
  },
  text: (r, n) => {
    const h = richOut(r, P(n).text);
    return h ? `<div class="${classes(r, n, "e e-text")}">${h}</div>` : null;
  },
  image: (r, n, eager) => {
    let p = P(n);
    let focal = "";
    // Fix round (library S5): a slot that takes the clinic's own doctor (the first one with a portrait).
    if (p.source === "doctor") {
      // Only an uploaded portrait counts: a starter stock face is not the clinic's doctor.
      // Fix round 5 (P0-B): on a service page, a doctor of that service only.
      const pool = pageDoctors(r.c.data, (r.page as unknown as { draft?: { page?: unknown } }).draft?.page, r.c.data.doctors, r.sh.honesty.vertical) ?? r.c.data.doctors;
      const d = pool.find((x) => !!doctorPhoto(x)?.src);
      const ph = d ? doctorPhoto(d) : null;
      if (d && ph?.src) { p = { ...p, src: ph.src, stock: undefined, alt: d.name, decorative: false, w: undefined, h: undefined }; focal = focalCls(ph.fx, ph.fy); }
    }
    const src = media(p.src);
    // Fix round 2 (photo policy, critique N6 / #13): a slot that shows the clinic's own place or team («استقبال»,
    // «الفرع») takes only the clinic's photo; its starter photo is a stand-in the editor badges and the site leaves out.
    const ownOnly = p.own === true && !src && isStock(p.stock);
    if (ownOnly && r.sh.honesty.examples === "hide") return null;
    const st = !src && isStock(p.stock) ? p.stock : null;
    const alt = p.decorative === true ? "" : txt(r.c, p.alt);
    const ratio = styleRatio(n) ?? RATIO(p.ratio);
    const cls = ratio ? "e e-image ratio" : "e e-image";
    const ov = n.style?.desktop?.treat === "cinematic" || n.style?.desktop?.treat === "duotone" ? '<span class="ov" aria-hidden="true"></span>' : "";
    if (!src && !st) {
      // Fix round 2 (critique N4 / #6): on the published page an empty photo slot is left out (its row rebalances),
      // never a blank decorative plate posing as a picture; only a backdrop behind a widget keeps its plate.
      if (r.sh.honesty.examples === "hide" && !(n.style?.cls ?? []).includes("backdrop") && p.plate_keep !== true) return null;
      // An empty slot shows an art plate of the theme (spec 026), never a cartoon; the editor adds «حط صورتك هنا».
      const kind = (typeof p.plate === "string" && p.plate !== "auto" ? p.plate : r.sh.theme.pack.plates.default) as PlateKind;
      const chip = r.sh.opts.editor ? `<span class="chip chip-ph">${escHtml(r.c.lang === "ar" ? "حط صورتك هنا — صورة حقيقية بتفرق" : "Add your own photo")}</span>` : "";
      return `<figure class="${classes(r, n, cls + " is-plate")}">${plateHtml(kind, `${r.c.site.subdomain}/${n.id}`, txt(r.c, p.letter))}${ov}${chip}</figure>`;
    }
    // Fix round 3: a focal point on any photo (fx / fy, 0–100), e.g. a face kept in a tall phone crop.
    if (!focal && (typeof p.fx === "number" || typeof p.fy === "number")) focal = focalCls(typeof p.fx === "number" ? p.fx : 50, typeof p.fy === "number" ? p.fy : 50);
    const inner = st ? stockImg(r, st, alt, eager, undefined, ratio, focal) : imgTag(r, src!, alt, int(p.w, 1200), int(p.h, 800), eager, focal);
    const to = p.link !== undefined ? linkOf(r, p.link) : null;
    const cap = txt(r.c, p.caption);
    const body = to ? `<a href="${escAttr(to.href)}"${to.ext ? ' rel="noopener" target="_blank"' : ""}>${inner}</a>` : inner;
    const ownEx = ownOnly && r.sh.honesty.examples === "badge" ? ` data-ex="${escAttr(r.c.lang === "ar" ? "مثال — حط صورة عيادتك" : "Example — add your clinic's photo")}"` : "";
    return `<figure class="${classes(r, n, cls)}"${st && r.sh.opts.editor ? ` data-ed-stock="${escAttr(st.people ? "people" : "1")}"` : ""}${ownEx}>${body}${ov}${cap ? `<figcaption>${escHtml(cap)}</figcaption>` : ""}</figure>`;
  },
  button: (r, n) => {
    const h = buttonsHtml(r, [P(n)], P(n).fallback === true);
    return h ? `<div class="${classes(r, n, "e e-button")}">${h}</div>` : null;
  },
  buttons: (r, n) => {
    const items = Array.isArray(P(n).items) ? (P(n).items as Record<string, unknown>[]) : [];
    const h = buttonsHtml(r, items, P(n).fallback === true);
    return h ? `<div class="${classes(r, n, "e e-buttons")}">${h}</div>` : null;
  },
  video: (r, n) => {
    const p = P(n);
    const prov = p.provider === "vimeo" ? "vimeo" : "youtube";
    const id = typeof p.vid === "string" && EMBEDS[prov].id.test(p.vid) ? p.vid : null;
    if (!id) return null;
    const title = txt(r.c, p.title) || "Video";
    const watch = prov === "youtube" ? `https://www.youtube.com/watch?v=${id}` : `https://vimeo.com/${id}`;
    const ratio = typeof p.ratio === "string" && /^(4:3|1:1|9:16)$/.test(p.ratio) ? ` r-${p.ratio.replace(":", "-")}` : "";
    const poster = media(p.poster);
    return `<div class="${classes(r, n, "e e-video")}"><div class="emb${ratio}" data-emb="${prov === "youtube" ? "yt" : "vm"}" data-id="${escAttr(id)}" data-title="${escAttr(title)}">` +
      `<a class="emb-f" href="${escAttr(watch)}" rel="noopener" target="_blank">${poster ? imgTag(r, poster, "", 1280, 720, false) : ""}` +
      `<span class="emb-play">${icon("play")}</span><span class="emb-t">${escHtml(title)}</span></a></div></div>`;
  },
  icon: (r, n) => {
    const p = P(n);
    const svg = icon(String(p.name ?? ""));
    if (!svg) return null;
    const label = txt(r.c, p.label);
    const sh = p.shape === "square" ? " sh-square" : p.shape === "none" ? "" : " sh-circle";
    return `<div class="${classes(r, n, "e e-icon")}"><span class="ib${sh}"${label ? ` role="img" aria-label="${escAttr(label)}"` : ""}>${svg}</span></div>`;
  },
  divider: (r, n) => `<hr class="${classes(r, n, "e e-divider")}">`,
  spacer: (r, n) => `<div class="${classes(r, n, "e e-spacer")}" aria-hidden="true"></div>`,
  list: (r, n) => {
    const p = P(n);
    const lang = r.c.lang === "ar" ? "ar" : "en";
    const items: { t: string; i: number; ex: boolean; req?: string }[] = (Array.isArray(p.items) ? p.items as Record<string, unknown>[] : []).map((it, i) => ({
      t: textHtml(r.c, it?.text), i, ex: it?.example === true && r.sh.honesty.examples === "badge",
      req: Array.isArray(it?.__req) ? `${REQ_LABEL[lang]}: ${(it.__req as string[]).map((k) => factLabel(k, lang)).join("، ")}` : undefined,
    })).filter((x) => x.t);
    // Fix round 2 («وعود العيادة»): a promises list also shows the clinic's other switched-on promises and its own lines.
    if (p.promises === true) {
      const pr = (r.c.data.proof ?? {}) as { promises?: unknown; promises_custom?: unknown };
      const have = new Set(items.map((x) => x.t));
      const extra: string[] = [];
      for (const k of Array.isArray(pr.promises) ? pr.promises : []) {
        const lab = typeof k === "string" ? promiseLabel(k, r.sh.honesty.vertical) : null;
        const t = lab ? escHtml(pick(lab, r.c.lang, r.c.def).text) : "";
        if (t && !have.has(t) && !(p.items as Record<string, unknown>[] | undefined)?.some((it) => Array.isArray(it?.__pk) && (it.__pk as string[]).includes(k as string))) extra.push(t);
      }
      for (const m of Array.isArray(pr.promises_custom) ? pr.promises_custom : []) {
        const t = m && typeof m === "object" ? escHtml(pick(m as I18n, r.c.lang, r.c.def).text.trim()) : "";
        if (t && !have.has(t)) extra.push(t);
      }
      const max = typeof p.limit === "number" ? p.limit : 6;
      for (const t of extra) if (items.length < max) items.push({ t, i: -1, ex: false });
    }
    // Fix round 3: the owner's own equipment lines (`proof.equipment`), nothing until typed.
    if (p.equipment === true) for (const m of equipmentOf(r.c.data)) { const t = escHtml(pick(m, r.c.lang, r.c.def).text.trim()); if (t) items.push({ t, i: -1, ex: false }); }
    // Fix round 3 (CRITIQUE3 P0-2): a promise list with fewer than three live lines does not render on the published
    // page — no lonely item under a big heading; its section collapses or keeps its other content (headings over a
    // promise list follow `promises:3`).
    if (p.promises === true && r.sh.honesty.examples === "hide" && items.length < 3) {
      if (r.sec) r.sec.lost = true;
      return null;
    }
    if (!items.length) return null;
    const ol = p.ordered === true;
    const ic = ol ? "" : icon(typeof p.icon === "string" ? p.icon : "check");
    const exA = ` data-ex="${r.c.lang === "ar" ? "مثال" : "Example"}"`;
    return `<${ol ? "ol" : "ul"} class="${classes(r, n, `e e-list${ol ? " ol" : ""}`)}">${items.map((x) => `<li${x.ex ? exA : ""}${x.req ? ` class="is-req" data-req="${escAttr(x.req)}"` : ""}>${ic}<span${x.i >= 0 ? ef(r, `items.${x.i}.text`) : ""}>${x.t}</span></li>`).join("")}</${ol ? "ol" : "ul"}>`;
  },
  steps: (r, n) => {
    const p = P(n);
    const items = (Array.isArray(p.items) ? p.items as Record<string, unknown>[] : []).map((it, i) => ({ h: textHtml(r.c, it?.title), t: textHtml(r.c, it?.text), d: txt(r.c, it?.time), i }))
      .filter((x) => x.h || x.t);
    if (!items.length) return null;
    const hz = p.layout === "horizontal";
    return `<ol class="${classes(r, n, `e e-steps${hz ? " hz" : ""}`)}">${items.map((x, k) => `<li><span class="n" aria-hidden="true">${escHtml(digits(r.c, String(k + 1).padStart(2, "0")))}</span><div>` +
      (x.h ? `<b${ef(r, `items.${x.i}.title`)}>${x.h}</b>` : "") + (x.t ? `<span class="ln"${ef(r, `items.${x.i}.text`)}>${x.t}</span>` : "") +
      (x.d ? `<small>${icon("clock")}${escHtml(x.d)}</small>` : "") + `</div></li>`).join("")}</ol>`;
  },
  quote: (r, n) => {
    const t = txt(r.c, P(n).text);
    if (!t) return null;
    const cite = txt(r.c, P(n).cite);
    return `<figure class="${classes(r, n, "e e-quote")}"><blockquote>${escHtml(t).replace(/\n/g, "<br>")}</blockquote>${cite ? `<figcaption>${escHtml(cite)}</figcaption>` : ""}</figure>`;
  },
  counter: (r, n) => {
    const p = P(n);
    const v = int(p.value, 0);
    const label = txt(r.c, p.label);
    const num = digits(r.c, String(v).replace(/\B(?=(\d{3})+(?!\d))/g, ","));
    return `<div class="${classes(r, n, "e e-counter")}"><b dir="ltr">${escHtml(txt(r.c, p.prefix))}<span${p.animate === true ? ` data-count="${v}"` : ""}>${num}</span>${escHtml(txt(r.c, p.suffix))}</b>${label ? `<span>${escHtml(label)}</span>` : ""}</div>`;
  },
  countdown: (r, n) => {
    const p = P(n);
    const until = typeof p.until === "string" ? p.until : "";
    const m = /^(\d{4}-\d{2}-\d{2})T(\d{2}:\d{2})$/.exec(until);
    if (!m) return null;
    return countdownHtml(r, classes(r, n, "e e-countdown"), until, txt(r.c, p.label), txt(r.c, p.ended));
  },
  map: (r, n) => {
    const p = P(n);
    const br = typeof p.branch === "string" ? r.c.data.branches.find((b) => b.id === p.branch) : undefined;
    const q = txt(r.c, p.query) || (br ? [dataTxt(r.c, r.c.data.clinic.name), dataTxt(r.c, br.address)].filter(Boolean).join(" ") : "");
    if (!q.trim()) return null;
    return `<div class="${classes(r, n, "e e-map")}">${mapFacade(r, q, int(p.zoom, 15))}</div>`;
  },
  social: (r, n) => {
    const items = (Array.isArray(P(n).items) ? P(n).items as Record<string, unknown>[] : []).flatMap((it) => {
      const l = parseLink(it?.url);
      const net = typeof it?.network === "string" ? it.network : "";
      return l?.kind === "url" && icon(net) ? [`<a href="${escAttr(l.url)}" rel="noopener" target="_blank" aria-label="${escAttr(net)}">${icon(net)}</a>`] : [];
    });
    if (!items.length) return null;
    const sh = P(n).shape === "square" ? " sq" : P(n).shape === "plain" ? " pl" : "";
    return `<div class="${classes(r, n, "e e-social" + sh)}">${items.join("")}</div>`;
  },
  accordion: (r, n) => {
    const items = Array.isArray(P(n).items) ? P(n).items as Record<string, unknown>[] : [];
    const rows = items.map((it, i) => {
      const q = textHtml(r.c, it?.title);
      const a = richOut(r, it?.body);
      return q && a ? `<details class="qa"${i === 0 && P(n).first_open === true ? " open" : ""}><summary${ef(r, `items.${i}.title`)}>${q}</summary><div class="ans"${ef(r, `items.${i}.body`)}>${a}</div></details>` : "";
    }).join("");
    return rows ? `<div class="${classes(r, n, "e e-accordion")}">${rows}</div>` : null;
  },
  tabs: (r, n) => {
    const items = (Array.isArray(P(n).items) ? P(n).items as Record<string, unknown>[] : [])
      .map((it, i) => ({ l: txt(r.c, it?.label), b: richOut(r, it?.body), i })).filter((x) => x.l && x.b);
    if (!items.length) return null;
    const tid = (i: number) => `t-${n.id}-${i}`;
    return `<div class="${classes(r, n, "e e-tabs")}"><div class="tl" role="tablist">${
      items.map((x, i) => `<button type="button" role="tab" id="${tid(i)}b" aria-controls="${tid(i)}" aria-selected="${i === 0}"${ef(r, `items.${x.i}.label`)}>${escHtml(x.l)}</button>`).join("")
    }</div>${items.map((x, i) => `<div class="tp" role="tabpanel" id="${tid(i)}" aria-labelledby="${tid(i)}b"><h3${ef(r, `items.${x.i}.label`)}>${escHtml(x.l)}</h3>${
      r.sh.opts.editor ? `<div${ef(r, `items.${x.i}.body`)}>${x.b}</div>` : x.b}</div>`).join("")}</div>`;
  },
  card: (r, n, eager) => {
    const p = P(n);
    const t = textHtml(r.c, p.title);
    const body = richOut(r, p.text);
    if (!t && !body) return null;
    const src = media(p.image);
    const st = !src && isStock(p.stock) ? p.stock : null;
    const to = p.link !== undefined ? linkOf(r, p.link) : null;
    const cta = txt(r.c, p.cta);
    const ic = !src && !st && typeof p.icon === "string" && icon(p.icon) ? `<span class="ib">${icon(p.icon)}</span>` : "";
    return `<article class="${classes(r, n, "e e-card")}">${src ? imgTag(r, src, txt(r.c, p.alt), 800, 500, eager) : st ? stockImg(r, st, txt(r.c, p.alt), eager, undefined, [4, 3]) : ""}<div class="cb">${ic}${t ? `<h3${ef(r, "title")}>${t}</h3>` : ""}${
      body ? `<div class="e-text"${ef(r, "text")}>${body}</div>` : ""
    }${to && cta ? `<a class="more" href="${escAttr(to.href)}"${to.ext ? ' rel="noopener" target="_blank"' : ""}>${escHtml(cta)}${icon("arrow", "ic flip")}</a>` : ""}</div></article>`;
  },
  logos: (r, n) => {
    const items = (Array.isArray(P(n).items) ? P(n).items as Record<string, unknown>[] : []).flatMap((it) => {
      const src = media(it?.src);
      if (!src) return [];
      const im = imgTag(r, src, txt(r.c, it.alt), 240, 96, false, "", 0.2);
      const to = it.link !== undefined ? linkOf(r, it.link) : null;
      return [`<li>${to ? `<a href="${escAttr(to.href)}"${to.ext ? ' rel="noopener" target="_blank"' : ""}>${im}</a>` : im}</li>`];
    });
    return items.length ? `<ul class="${classes(r, n, "e e-logos" + (P(n).gray === true ? " gray" : ""))}">${items.join("")}</ul>` : null;
  },
  badge: (r, n) => {
    const t = textHtml(r.c, P(n).text);
    if (!t) return null;
    const tone = ["primary", "accent", "soft", "dark", "light", "success"].includes(String(P(n).tone)) ? String(P(n).tone) : "soft";
    const ic = typeof P(n).icon === "string" ? icon(String(P(n).icon)) : "";
    return `<p class="${classes(r, n, `e badge2 tn-${tone}`)}">${ic}<span>${t}</span></p>`;
  },
  menu: (r, n) => {
    const items = (Array.isArray(P(n).items) ? P(n).items as Record<string, unknown>[] : []).flatMap((it) => {
      const to = linkOf(r, it?.link);
      const l = txt(r.c, it?.label);
      return to && l ? [`<a href="${escAttr(to.href)}"${to.ext ? ' rel="noopener" target="_blank"' : ""}>${escHtml(l)}</a>`] : [];
    });
    return items.length ? `<nav class="${classes(r, n, "e e-menu" + (P(n).layout === "column" ? " col" : ""))}">${items.join("")}</nav>` : null;
  },
  gallery: (r, n) => {
    const h = RENDERERS.gallery(v1Section(n, "gallery"), r.c, n.id);
    return h ? `<div class="${classes(r, n, "e e-gallery w")}">${h}</div>` : null;
  },
  slideshow: (r, n, eager) => {
    const items = (Array.isArray(P(n).images) ? P(n).images as Record<string, unknown>[] : []).flatMap((it, i) => {
      const src = media(it?.src);
      if (!src) return [];
      const cap = txt(r.c, it.caption);
      return [`<figure id="ss-${n.id}-${i}">${imgTag(r, src, txt(r.c, it.alt), 1600, 900, eager && i === 0)}${cap ? `<figcaption>${escHtml(cap)}</figcaption>` : ""}</figure>`];
    });
    if (!items.length) return null;
    const dots = P(n).dots !== false && items.length > 1
      ? `<nav class="dots">${items.map((_, i) => `<a href="#ss-${n.id}-${i}" aria-label="${i + 1}"></a>`).join("")}</nav>` : "";
    return `<div class="${classes(r, n, "e e-slides")}"><div class="ss" tabindex="0">${items.join("")}</div>${dots}</div>`;
  },
  embed: (r, n) => {
    const p = P(n);
    const u = embedParts(p.url);
    if (!u) return null;
    const title = txt(r.c, p.title) || u.hostname;
    const size = typeof p.size === "string" && /^(16:9|4:3|1:1|9:16|sm|md|lg|xl)$/.test(p.size) ? p.size.replace(":", "-") : "md";
    // The editor's canvas never loads other sites: a labelled card stands for the frame (the preview shows it live).
    if (r.sh.opts.editor || r.sh.opts.embedCards) return `<div class="${classes(r, n, "e e-embed s-" + size)}"><div class="emb-ph">${icon("globe")}<b>${escHtml(u.hostname)}</b><span>${escHtml(title)}</span></div></div>`;
    return `<div class="${classes(r, n, "e e-embed s-" + size)}"><iframe src="${escAttr(u.href)}" title="${escAttr(title)}" sandbox="${EMBED_SANDBOX}" ` +
      `loading="lazy" referrerpolicy="strict-origin-when-cross-origin" allow="fullscreen; picture-in-picture; encrypted-media; clipboard-write" allowfullscreen></iframe></div>`;
  },
  table: (r, n) => {
    const p = P(n);
    const cols = Math.min(6, Math.max(1, int(p.cols, 3)));
    const rows = (Array.isArray(p.rows) ? p.rows as Record<string, unknown>[] : []).map((row, i) => ({ i, cells: Array.from({ length: cols }, (_, c) => textHtml(r.c, row?.[`c${c + 1}`])) }))
      .filter((x) => x.cells.some((c) => c));
    if (!rows.length) return null;
    const head = p.header === true && rows.length > 1 ? rows[0] : null;
    const body = head ? rows.slice(1) : rows;
    const cap = txt(r.c, p.caption);
    const cell = (tag: string, row: { i: number; cells: string[] }, c: number, extra = "") => `<${tag}${extra}${ef(r, `rows.${row.i}.c${c + 1}`)}>${row.cells[c]}</${tag}>`;
    return `<div class="${classes(r, n, "e e-table" + (p.striped === true ? " zebra" : "") + (p.first === true ? " first" : ""))}"><div class="tb-w" tabindex="0"><table>` +
      (cap ? `<caption>${escHtml(cap)}</caption>` : "") +
      (head ? `<thead><tr>${head.cells.map((_, c) => cell("th", head, c, ' scope="col"')).join("")}</tr></thead>` : "") +
      `<tbody>${body.map((row) => `<tr>${row.cells.map((_, c) => (c === 0 && p.first === true ? cell("th", row, c, ' scope="row"') : cell("td", row, c))).join("")}</tr>`).join("")}</tbody></table></div></div>`;
  },
  code: (r, n) => {
    // The owner's code never enters this page: a sandboxed frame (no same-origin) on the separate code origin.
    const code = r.sh.code;
    if (!code) return null;
    const p = P(n);
    const title = txt(r.c, p.title) || "Custom content";
    const src = code.base + codeFile(r.codeSlug ?? r.page.slug, n.id);
    const mode = p.height === "fixed" ? "fixed" : "auto";
    return `<div class="${classes(r, n, "e e-code")}"><iframe class="code-f" src="${escAttr(src)}" title="${escAttr(title)}" sandbox="${CODE_SANDBOX}" ` +
      `loading="lazy" referrerpolicy="no-referrer" data-code="${mode}"></iframe></div>`;
  },
  logo: (r, n) => {
    const name = dataHtml(r.c, r.c.data.clinic.name);
    const logo = safeImage(r.c.data.clinic.logo_url);
    const ini = monogram(dataTxt(r.c, r.c.data.clinic.name));
    const mark = logo ? `<img src="${escAttr(logo)}" alt="" width="96" height="96">` : `<span class="mono" aria-hidden="true">${escHtml(ini)}</span>`;
    const inner = `${mark}${P(n).name !== false && name ? `<span>${name}</span>` : ""}`;
    return `<div class="${classes(r, n, "e e-logo")}">${P(n).link !== false ? `<a href="${escAttr(r.c.href(""))}">${inner}</a>` : `<span>${inner}</span>`}</div>`;
  },
};

export function countdownHtml(r: R, cls: string, until: string, label: string, ended: string): string {
  const [d, t] = until.split("T");
  const date = formatDate(d, r.c);
  const L = r.c.lang === "ar" ? ["يوم", "ساعة", "دقيقة", "ثانية"] : ["days", "hours", "min", "sec"];
  return `<div class="${cls}" data-until="${escAttr(until)}">${label ? `<p>${escHtml(label)}</p>` : ""}<div class="cd" hidden>${
    L.map((x) => `<span><b>00</b>${escHtml(x)}</span>`).join("")
  }</div><p class="cd-date">${escHtml(r.c.ui.until)} ${escHtml(date ?? d)} ${escHtml(t)}</p><p class="cd-end" hidden>${escHtml(ended || r.c.ui.until + " " + (date ?? d))}</p></div>`;
}

export function mapFacade(r: R, q: string, zoom: number, addr = true): string {
  const search = "https://www.google.com/maps/search/?api=1&query=" + encodeURIComponent(q);
  return `<div class="emb map" data-emb="gm" data-id="${escAttr(cut(q, 200))}" data-z="${Math.min(20, Math.max(3, zoom))}" data-title="${escAttr(r.c.ui.map)}">` +
    // Fix round 3 (CRITIQUE3 P2-19): a compact address card, not a fake map illustration; the real map loads on tap.
    `<a class="emb-f" href="${escAttr(search)}" rel="noopener" target="_blank"><span class="emb-play">${icon("pin")}</span>${addr ? `<span class="emb-a">${escHtml(cut(q, 200))}</span>` : ""}<span class="emb-t">${escHtml(r.c.ui.map)}</span></a></div>`;
}

// ------------------------------------------------------------------------------------------------ widgets
const WIDGETS: Record<string, El> = {
  offer: (r, n) => {
    const p = P(n);
    const t = textHtml(r.c, p.title);
    const b = richOut(r, p.body === undefined ? undefined : Object.fromEntries(Object.entries(p.body as I18n).map(([k, v]) => [k, richEscape(v)])));
    if (!t && !b) return null;
    const note = textHtml(r.c, p.note);
    const until = typeof p.until === "string" ? formatDate(p.until, r.c) : null;
    const cta = buttonsHtml(r, [{ link: "@book", size: "lg", variant: "white" }], true);
    const cd = p.countdown === true && typeof p.until === "string" && /^\d{4}-\d{2}-\d{2}$/.test(p.until)
      ? countdownHtml(r, "e-countdown", `${p.until}T23:59`, "", "") : "";
    return `<div class="offer">${until ? `<p class="badge">${icon("star")}<span>${escHtml(r.c.ui.until)} ${escHtml(until)}</span></p>` : ""}${t ? `<h2>${t}</h2>` : ""}${
      b ? `<div class="offer-body">${b}</div>` : ""
    }${cd}${note ? `<p class="note">${note}</p>` : ""}${cta ? `<div class="actions">${cta}</div>` : ""}</div>`;
  },
  doctor: (r, n) => {
    // No doctor chosen yet (a library design): the clinic's first doctor stands in.
    const d = r.c.data.doctors.find((x) => x.id === P(n).doctor) ?? (P(n).doctor ? null : r.c.data.doctors[0] ?? null);
    if (!d) return null;
    const name = dataHtml(r.c, d.name);
    if (!name) return null;
    const meta = [dataHtml(r.c, d.title), dataHtml(r.c, d.specialty)].filter(Boolean).join(" · ");
    const btn = P(n).button !== false ? buttonsHtml(r, [{ link: "@book", variant: "outline" }], false) : "";
    return `<article class="doc1"><span class="av" aria-hidden="true">${escHtml(initial(dataTxt(r.c, d.name)))}</span><h3>${name}</h3>${meta ? `<p>${meta}</p>` : ""}${btn}</article>`;
  },
  specialties: (r, n) => {
    const seen = new Map<string, string>();
    for (const row of [...r.c.data.services, ...r.c.data.doctors]) {
      const k = dataTxt(r.c, row.specialty);
      if (k && !seen.has(k)) seen.set(k, dataHtml(r.c, row.specialty));
    }
    if (!seen.size) return null;
    return `${head2(r, P(n).title, P(n).intro)}<ul class="chips2">${[...seen.values()].slice(0, 40).map((h) => `<li>${icon("plus")}<span>${h}</span></li>`).join("")}</ul>`;
  },
  branches: (r, n) => {
    const cards = r.c.data.branches.map((b) => {
      const name = dataHtml(r.c, b.name);
      const addr = dataHtml(r.c, b.address);
      const ph = phoneShow(b.phone), tel = telUrl(b.phone);
      const rows = hoursRows(b.hours, r.c);
      const q = [dataTxt(r.c, r.c.data.clinic.name), dataTxt(r.c, b.address)].filter(Boolean).join(" ");
      const map = P(n).map !== false && dataTxt(r.c, b.address) ? mapFacade(r, q, 15, false) : "";
      if (!addr && !ph && !rows && !map) return "";
      return `<article class="branch card${map ? " has-map" : ""}"><div>${name ? `<h3>${name}</h3>` : ""}${addr ? `<p class="line">${icon("pin")}<span>${addr}</span></p>` : ""}${
        ph && tel ? `<p class="line">${icon("phone")}<a href="${escAttr(tel)}" dir="ltr">${escHtml(ph)}</a></p>` : ""
      }${rows}</div>${map}</article>`;
    }).filter(Boolean);
    if (!cards.length) return null;
    return `${head2(r, P(n).title, undefined)}<div class="br2">${cards.join("")}</div>`;
  },
  stats: (r, n) => {
    const p = P(n);
    const d = r.c.data;
    const specs = new Set([...d.services, ...d.doctors].map((x) => dataTxt(r.c, x.specialty)).filter(Boolean)).size;
    const items = (Array.isArray(p.items) ? p.items as Record<string, unknown>[] : []).flatMap((it) => {
      const kind = String(it?.kind ?? "");
      const v = kind === "doctors" ? d.doctors.length : kind === "services" ? d.services.length : kind === "branches" ? (d.branches.length > 1 ? d.branches.length : 0)
        : kind === "specialties" ? specs : int(it?.value, 0);
      if (!v) return [];
      const label = txt(r.c, it?.label) ||
        (kind === "doctors" ? r.c.ui.doctorsLabel : kind === "services" ? r.c.ui.servicesLabel : kind === "branches" ? r.c.ui.branchesLabel : kind === "specialties" ? (r.c.lang === "ar" ? "تخصصات" : "Specialties") : "");
      return [`<li><b dir="ltr"><span${p.animate === true ? ` data-count="${v}"` : ""}>${v}</span>${escHtml(txt(r.c, it?.suffix))}</b><span>${escHtml(label)}</span></li>`];
    });
    const logo = p.logo === true ? safeImage(d.clinic.logo_url) : null;
    if (!items.length && !logo) return null;
    const body = `${logo ? `<img class="st-logo" src="${escAttr(logo)}" alt="" width="96" height="96">` : ""}${items.length ? `<ul class="stats2">${items.join("")}</ul>` : ""}`;
    return p.card === true ? `<div class="st-card">${body}</div>` : body;
  },
  call: (r, n) => {
    if (!r.c.tel) return null;
    const label = txt(r.c, P(n).label) || r.c.ui.call;
    const num = P(n).number !== false && r.c.phone ? ` <span class="num" dir="ltr">${escHtml(r.c.phone)}</span>` : "";
    const v = VARIANT[String(P(n).variant)] ?? "btn-p";
    return `<a class="btn ${v} btn-lg" href="${escAttr(r.c.tel)}">${icon("phone")}<span>${escHtml(label)}</span>${num}</a>`;
  },
  insurance: (r, n) => {
    const items = (Array.isArray(P(n).items) ? P(n).items as Record<string, unknown>[] : []).flatMap((it) => {
      const name = txt(r.c, it?.name);
      const logo = media(it?.logo);
      return name || logo ? [`<li>${logo ? imgTag(r, logo, name, 200, 80, false, "", 0.2) : ""}${name ? `<span>${escHtml(name)}</span>` : ""}</li>`] : [];
    });
    return items.length ? `${head2(r, P(n).title, undefined)}<ul class="ins">${items.join("")}</ul>` : null;
  },
  qr: (r, n) => {
    const code = typeof P(n).code === "string" && /^[a-z0-9-]{3,24}$/.test(String(P(n).code)) ? String(P(n).code) : null;
    if (!code) return null;
    const label = txt(r.c, P(n).label);
    const sz = int(P(n).size, 160);
    return `<a class="qr2" href="${escAttr(r.c.root)}q/${code}"><img src="${escAttr(r.c.root)}q/${code}.svg" alt="${escAttr(label || "QR")}" width="${sz}" height="${sz}" loading="lazy">${label ? `<span>${escHtml(label)}</span>` : ""}</a>`;
  },
  lang_switch: (r) => {
    const others = r.c.langs.filter((l) => l.code !== r.c.lang);
    if (!others.length) return null;
    return `<nav class="langs2" aria-label="${escAttr(r.c.ui.language)}">${
      others.map((l) => `<a href="${escAttr(r.c.href(r.page.slug, l.code))}" hreflang="${escAttr(l.code)}" lang="${escAttr(l.code)}" dir="${l.dir}">${escHtml(l.name)}</a>`).join("")
    }</nav>`;
  },
  header: (r, n) => headerHtml(r, P(n)),
  footer: (r, n) => {
    const p = P(n);
    const inner = RENDERERS.footer(v1Section(n, "footer"), r.c, n.id) ?? "";
    const links = (Array.isArray(p.links) ? p.links as Record<string, unknown>[] : []).flatMap((it) => {
      const to = linkOf(r, it?.link);
      const l = txt(r.c, it?.label);
      return to && l ? [`<a href="${escAttr(to.href)}"${to.ext ? ' rel="noopener" target="_blank"' : ""}>${escHtml(l)}</a>`] : [];
    });
    const soc = (Array.isArray(p.social) ? p.social as Record<string, unknown>[] : []).flatMap((it) => {
      const l = parseLink(it?.url);
      const net = typeof it?.network === "string" ? it.network : "";
      return l?.kind === "url" && icon(net) ? [`<a href="${escAttr(l.url)}" rel="noopener" target="_blank" aria-label="${escAttr(net)}">${icon(net)}</a>`] : [];
    });
    let out = inner;
    if (links.length) out = out.replace('<nav class="foot-links">', `<nav class="foot-links">${links.join("")}`);
    if (soc.length) out = out.replace("</div><nav", `<div class="soc">${soc.join("")}</div></div><nav`);
    return `<footer class="foot">${out}</footer>`;
  },
};

/** The site header (spec 026 widgets3.ts): the menu comes from the page's sections (auto), the owner's links, or none. */
function headerHtml(r: R, p: Record<string, unknown>): string {
  const { c, page } = r;
  const minimal = chromeOf(page) === "minimal";
  const nav: { href: string; label: string }[] = [];
  if (!minimal && p.menu !== "none") {
    if (p.menu === "custom") {
      for (const it of (Array.isArray(p.items) ? p.items as Record<string, unknown>[] : [])) {
        const to = linkOf(r, it?.link);
        const l = txt(c, it?.label);
        if (to && l && !(to.href.startsWith("#") && r.shown && !r.shown.has(to.href.slice(1)))) nav.push({ href: to.href, label: cut(l, 28) });
      }
    } else {
      for (const s of page.draft.sections) {
        const l = txt(c, s.props?.menu);
        // Fix round 2 (critique N5): no menu link to a section that collapsed on this page.
        if (l && typeof s.props?.anchor === "string" && (!r.shown || r.shown.has(anchorOf(s)))) nav.push({ href: "#" + anchorOf(s), label: cut(l, 28) });
      }
      // Spec 030: a site with more pages lists them (a new page used to be unreachable until the owner built a
      // custom menu): Home, then the content pages in their order; a page opts out with «تظهر في قائمة الموقع».
      const others = r.sh.pages.filter((x) => x.slug !== "" && x.kind === "page" && x.draft.page?.nav !== false && x.draft.page?.noindex !== true &&
        !/^(privacy|terms|thanks|thank-you|404)(-|$)/.test(x.slug) && !(x.slug in r.sh.variants));
      if (others.length) {
        nav.length = 0;
        for (const x of others.slice(0, 7)) {
          const l = pick(x.title, c.lang, r.sh.def).text.trim() || x.slug;
          nav.push({ href: c.href(x.slug), label: cut(l, 28) });
        }
      }
      if (page.slug !== "" || others.length) nav.unshift({ href: c.href(""), label: c.ui.home });
    }
  }
  return header3(r, minimal ? { ...p, util: false } : p, nav);
}

// ------------------------------------------------------------------------------------------------ tree
interface R2 extends R {
  notFound?: boolean;
}

/** Editor canvas only: an item that shows nothing on the page (no text yet, no picture, no clinic data, custom code)
 * keeps a selectable placeholder; the editor labels it by `data-ed-ph` (its type). */
function placeholder(r: R, n: Node): string | null {
  if (!r.sh.opts.editor) return null;
  // A video without its id yet shows its cover (often a platform sample) so the design keeps its look.
  const poster = n.type === "video" ? media(P(n).poster) : null;
  if (poster) return `<div class="${classes(r, n, "e ed-ph ed-poster")}" data-ed-ph="video"><img src="${escAttr(poster)}" alt=""></div>`;
  return `<div class="${classes(r, n, "e ed-ph")}" data-ed-ph="${escAttr(n.type)}"></div>`;
}

/** Element types that only frame content (a section left with only these after losing its widgets collapses). */
const FRAME_TYPES = new Set(["eyebrow", "heading", "text", "button", "buttons", "divider", "spacer", "badge", "icon", "menu", "social", "lang_switch", "call", "whatsapp", "contact"]);

/** The honesty markers of a node as classes and a badge (editor and preview only; honesty.ts). */
export function marked(r: R, n: Node, html: string): string {
  const m = (n.props ?? {}) as Marks;
  const lang = r.c.lang === "ar" ? "ar" : "en";
  let out = html;
  const add: string[] = [];
  let attr = "";
  if (m.__ex) {
    add.push("is-ex");
    attr += ` data-ex="${escAttr(EX_LABEL[lang])}"`;
  }
  if (m.__hint) {
    add.push("is-hint");
    attr += ` data-hint="${escAttr(HINT_LABEL[lang])}"`;
  }
  if (m.__req?.length) {
    add.push("is-req");
    attr += ` data-req="${escAttr(`${REQ_LABEL[lang]}: ${m.__req.map((k) => factLabel(k, lang)).join("، ")}`)}"`;
  }
  if (add.length) out = out.replace(/^<([a-z0-9]+)([^>]*?) class="([^"]*)"/, (_m, t, a, c) => `<${t}${a} class="${c} ${add.join(" ")}"${attr}`);
  if (m.__note) {
    const t = pick(m.__note, r.c.lang, r.c.def).text.trim();
    if (t) out += `<p class="ed-note" data-hint="${escAttr(HINT_LABEL[lang])}">${escHtml(t)}</p>`;
  }
  return out;
}

function itemHtml(r: R, n: Node, eager: boolean): string | null {
  const h = itemHtmlRaw(r, n, eager);
  const sec = r.sec;
  if (sec) {
    const d = NODES[n.type];
    if (!h) {
      if (d?.kind === "widget" || (n.props as Marks | undefined)?.__ex) sec.lost = true;
    } else if (!r.sh.opts.editor || !/^<div class="[^"]*\bed-ph\b/.test(h)) {
      if (n.type === "heading" && P(n).level === "h1") sec.h1 = true;
      const plate = n.type === "image" && h.includes(" is-plate");
      if (!FRAME_TYPES.has(n.type) && !(n.type === "insurance" && (n.props as Record<string, unknown> | undefined)?.variant === "payments") && !plate && !(n.props as Marks | undefined)?.__hint) sec.solid = true;
    }
  }
  return h ? marked(r, n, h) : h;
}

function itemHtmlRaw(r: R, n: Node, eager: boolean): string | null {
  // Custom code never runs in the editor canvas (its sandboxed preview lives in the inspector).
  if (n.type === "code" && r.sh.opts.editor) return placeholder(r, n);
  const el = ELEMENTS[n.type];
  if (el) return el(r, n, eager) ?? placeholder(r, n);
  const w = WIDGETS3[n.type] ?? WIDGETS[n.type];
  const d = NODES[n.type];
  let inner: string | null = null;
  if (w) inner = w(r, n, eager);
  else if (d?.v1 && RENDERERS[d.v1]) inner = RENDERERS[d.v1](v1Section(n, d.v1), r.c, n.id);
  if (!inner) return placeholder(r, n);
  return `<div class="${classes(r, n, `w w-${n.type}${d?.v1 ? ` s-${d.v1}` : ""}`)}">${inner}</div>`;
}

function columnHtml(r: R, n: Node, eager: boolean): string | null {
  if ((n.props as Marks | undefined)?.__gone) return null;
  const kids = n.children ?? [];
  const parts = kids.map((k) => itemHtml(r, k, eager)).filter((x): x is string => !!x);
  // A column whose items all had nothing to show (empty clinic data) is left out, like a v1 section.
  if (kids.length && !parts.length) return null;
  // A column the author left empty is published as built (a deliberate gap); the library's own heads never leave one
  // (fix round 4: a page head with nothing at its end is a one-column row).
  return `<div class="${classes(r, n, "cl")}">${parts.join("")}</div>`;
}

function rowHtml(r: R, n: Node, eager: boolean): string | null {
  const fr = LAYOUTS[typeof n.props?.layout === "string" && LAYOUTS[n.props.layout] ? n.props.layout : "1"];
  const total = fr.reduce((a, b) => a + b, 0);
  const outer = r.frac ?? 1;
  const cols = (n.children ?? []).map((c, i) => {
    r.frac = outer * ((fr[i] ?? 1) / total);
    const h = columnHtml(r, c, eager);
    r.frac = outer;
    return h;
  });
  const kept = cols.filter((x): x is string => x !== null);
  if (!kept.length) return null;
  let layout = typeof n.props?.layout === "string" && LAYOUTS[n.props.layout] ? n.props.layout : "1";
  // A column with nothing to show is left out and the row closes up: even columns, and `rw-n` so a split the row's
  // own style sets per breakpoint (a 5/7 kept on tablets) does not leave the empty track behind (CRITIQUE4 P1-7).
  const narrowed = kept.length !== cols.length && !r.sh.opts.editor;
  if (narrowed) layout = ["1", "1-1", "1-1-1", "1-1-1-1"][kept.length - 1];
  return marked(r, n, `<div class="${classes(r, n, `rw l-${layout}${narrowed ? " rw-n" : ""}`)}">${kept.join("")}</div>`);
}

export function sectionHtml2(r: R, n: Node, tag = "section", extra = ""): string | null {
  const eager = r.first === n.id;
  const outer = r.sec;
  const sec = { lost: (n.props as Marks | undefined)?.__lost === true, solid: false, h1: false };
  r.sec = tag === "section" ? sec : undefined;
  const rows = (n.children ?? []).map((x) => rowHtml(r, x, eager)).filter((x): x is string => !!x);
  r.sec = outer;
  if (!rows.length && !r.sh.opts.editor) return null;
  const p = n.props ?? {};
  // Fix round (critique P0-6, P0-9, P1-12): a section that lost its widgets / examples and keeps only a frame (eyebrow,
  // heading, text, buttons) collapses: no orphan «حالات حقيقية من العيادة» over nothing.
  if (tag === "section" && !r.sh.opts.editor && sec.lost && !sec.solid && !sec.h1 && p.collapse !== "never") return null;
  const cls = ["sc", extra];
  if (p.width === "wide") cls.push("wide");
  if (p.width === "full") cls.push("full");
  if (p.tone === "dark") cls.push("tone-dark");
  if (p.surface === "sunken" || p.surface === "surface" || p.surface === "dark") cls.push(`sf-${p.surface}`);
  if (p.cover === true && rows.length > 1) cls.push("has-cover");
  if (n.style?.sticky === true) cls.push("sticky");
  const id = tag === "section" ? ` id="${escAttr(anchorOf(n))}"` : "";
  return marked(r, n, `<${tag}${id} class="${classes(r, n, cls.filter(Boolean).join(" "))}"><div class="in">${rows.join("")}</div></${tag}>`);
}

// ------------------------------------------------------------------------------------------------ page
function firstText(r: R, page: PageV2): string {
  for (const n of nodesOf(page.draft.sections)) {
    if (n.type === "text") {
      const t = richPlain(pick(n.props?.text as I18n, r.c.lang, r.c.def).text);
      const e = expand(r.c, t).trim();
      if (e) return e;
    }
  }
  return "";
}

export function renderPageV2(sh: Shared2, page: PageV2, lang: Language, notFound = false): string {
  setIconWeight(sh.theme.pack.icons);
  const { c, path, root, ui, href } = makeCtx(sh, page, lang, notFound);
  const styled = sh.styled.get(notFound ? "" : page.slug) ?? new Set<string>();
  const r: R2 = { c, sh, page, styled, first: page.draft.sections[0]?.id ?? null, anchors: new Map(), notFound, seen: new Set() };
  const chrome = notFound ? "full" : chromeOf(page);
  const needs = pageNeeds(sh, page);
  const main: string[] = [];
  if (notFound) {
    main.push(`<section class="sc nf"><div class="in narrow"><h1>${escHtml(ui.notFound)}</h1><p>${escHtml(ui.notFoundText)}</p><p><a class="btn btn-p" href="${escAttr(href(""))}">${escHtml(ui.backHome)}</a></p></div></section>`);
  } else {
    for (const s of page.draft.sections) {
      const h = sectionHtml2(r, s);
      if (h) main.push(h);
    }
  }
  r.shown = new Set([...main.join("").matchAll(/<section id="([^"]+)"/g)].map((m) => m[1]));
  r.codeSlug = "";
  const header = chrome === "none" ? "" : (sh.header ? sectionHtml2(r, sh.header, "div", "sc-hdr") : null) ??
    `<div class="sc sc-hdr"><div class="in">${headerHtml(r, { logo: true, menu: "auto", call: true, langs: true })}</div></div>`;
  const footer = chrome !== "none" && sh.footer ? sectionHtml2(r, sh.footer, "div", "sc-ftr") ?? "" : "";
  r.codeSlug = undefined;

  // Head.
  const clinic = dataTxt(c, sh.data.clinic.name);
  const ps = page.draft.page ?? {};
  const seoTitle = !notFound ? txt(c, ps.seo_title) : "";
  const ptitle = pick(page.title, lang.code, sh.def).text.trim();
  const title = notFound ? `${ui.notFound} | ${clinic}` : seoTitle ? seoTitle
    : page.slug === "" ? (ptitle && ptitle !== clinic ? `${clinic} | ${ptitle}` : clinic) : `${ptitle} | ${clinic}`;
  const desc = notFound ? "" : cut(txt(c, ps.seo_desc) || firstText(r, page), 160);
  const def = sh.def;
  const alternates = notFound ? "" : sh.langs.map((l) =>
    `<link rel="alternate" hreflang="${escAttr(l.code)}" href="${escAttr(sh.origin + pagePath(page.slug, l.code, def))}">`
  ).join("") + `<link rel="alternate" hreflang="x-default" href="${escAttr(sh.origin + pagePath(page.slug, def, def))}">`;
  const variantOf = notFound ? undefined : sh.variants[page.slug];
  const noindex = sh.opts.preview || notFound || variantOf !== undefined || ps.noindex === true;
  const withPx = !!sh.px && !notFound && pixelAllowed(sh.site.subdomain, page.slug) && (variantOf === undefined || pixelAllowed(sh.site.subdomain, variantOf));
  const canonical = sh.origin + (variantOf !== undefined ? pagePath(variantOf, lang.code, def) : path);
  const og = !notFound && media(ps.og_image) ? `<meta property="og:image" content="${escAttr(sh.origin + ps.og_image)}">` : "";
  // Spec 030: site-wide settings kept on the home page — the tab icon, Google Analytics, Search Console.
  const homeSet = sh.pages.find((p) => p.slug === "")?.draft.page ?? {};
  const ga = notFound ? null : ga4Of(sh);
  if (ga) needs.frames.add("ga");
  const favicon = media(homeSet.favicon) ?? (safeImage(sh.data.clinic.logo_url)?.startsWith("/") ? sh.data.clinic.logo_url! : null);
  const gsc = typeof homeSet.gsc === "string" && /^[A-Za-z0-9_-]{20,100}$/.test(homeSet.gsc) && !sh.opts.preview ? homeSet.gsc : null;
  const csp = pageCsp(CSP2, needs.frames, withPx, sh.code?.origin).replace(/; frame-ancestors 'none'$/, "");
  const pageSlug = notFound ? "" : page.slug;
  const pcss = sh.pageCss.get(pageSlug) ?? "";
  const headHtml = `<head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">` +
    `<meta http-equiv="Content-Security-Policy" content="${escAttr(csp)}">` +
    `<title>${escHtml(cut(title, 90))}</title>` + (desc ? `<meta name="description" content="${escAttr(desc)}">` : "") +
    (noindex ? `<meta name="robots" content="noindex, nofollow">` : "") +
    `<meta name="theme-color" content="${escAttr(sh.theme.roles.bg)}">` +
    (notFound ? "" : `<link rel="canonical" href="${escAttr(canonical)}">`) + (variantOf !== undefined ? "" : alternates) +
    `<meta property="og:type" content="website"><meta property="og:title" content="${escAttr(cut(title, 90))}">` +
    (desc ? `<meta property="og:description" content="${escAttr(desc)}">` : "") + og +
    `<link rel="icon" href="${favicon ? escAttr(favicon) : "data:,"}">` + (favicon ? `<link rel="apple-touch-icon" href="${escAttr(favicon)}">` : "") +
    (gsc && page.slug === "" && !notFound ? `<meta name="google-site-verification" content="${escAttr(gsc)}">` : "") +
    sh.theme.pack.preload.map((f) => `<link rel="preload" href="/_fonts/${escAttr(f)}" as="font" type="font/woff2" crossorigin>`).join("") +
    `<link rel="stylesheet" href="${escAttr(root)}assets/site.css">` +
    (pcss ? `<link rel="stylesheet" href="${escAttr(root)}${pageCssFile(pageSlug)}">` : "") + `</head>`;

  // Phone action bar (spec 026 § 4.15): call · WhatsApp · book (the one filled button), floating in noir; on desktop
  // a WhatsApp button at the inline end instead. Off when the page turns the bar off.
  const dockItems: string[] = [];
  const wa = !notFound && ps.dock !== false ? waFor(r) : null;
  if (!notFound && ps.dock !== false) {
    if (c.tel) dockItems.push(`<a class="btn btn-o" href="${escAttr(c.tel)}">${icon("phone")}<span>${escHtml(ui.dockCall)}</span></a>`);
    if (wa) dockItems.push(`<a class="btn btn-wa" href="${escAttr(wa)}" rel="noopener" target="_blank">${icon("whatsapp")}<span>${escHtml(ui.whatsapp)}</span></a>`);
    const book = bookHref(c);
    if (book) dockItems.push(`<a class="btn btn-p" href="${escAttr(book)}">${icon("calendar")}<span>${escHtml(ui.dockBook)}</span></a>`);
  }
  // Fix round: the bar is an opaque full-width bar on every theme (Noir's floating pill covered content and read as a
  // toast); the pack's phoneBar setting only changes the corner radius now.
  const float = sh.theme.pack.compose.phoneBar === "floating" ? " soft" : "";
  const dock = dockItems.length ? `<nav class="dock dkn-${dockItems.length}${dockItems.length === 3 ? " n3" : ""}${float}" aria-label="${escAttr(ui.call)}">${dockItems.join("")}</nav>` : "";
  const fab = wa ? `<a class="wa-fab" href="${escAttr(wa)}" rel="noopener" target="_blank" aria-label="${escAttr(ui.whatsapp)}">${icon("whatsapp")}<span>${escHtml(ui.whatsapp)}</span></a>` : "";
  // Unsplash attribution (API terms): every starter photo of the page, linked to the photographer and to Unsplash.
  const stocks = notFound ? [] : uniqStocks([...stocksIn([chrome === "none" ? null : sh.header, page.draft.sections, chrome === "none" ? null : sh.footer]),
    ...dataStocks(sh, { doctors: needs.dataDoctors, branches: needs.dataBranches })]);
  const photoCredits = stocks.length ? `<p class="photo-credits">${escHtml(lang.code === "ar" ? "الصور:" : "Photos:")} ${stocks.map((x) =>
    `<a href="${escAttr(x.author_url + "?utm_source=synapse&utm_medium=referral")}" rel="noopener nofollow" target="_blank">${escHtml(x.author)}</a> / <a href="https://unsplash.com/?utm_source=synapse&utm_medium=referral" rel="noopener nofollow" target="_blank">Unsplash</a>`).join(" · ")}</p>` : "";
  const credit = photoCredits + creditHtml(sh, lang);
  // Fix round P0-8: an overlay header floats only over a cover photo; over any other first section (inner pages, a
  // page whose hero has no photo) it sits in the flow with its own background, so nothing hides under it.
  const ovCover = /^<section[^>]*\bhas-cover\b/.test(main[0] ?? "");
  const bodyCls = `v2 v3 th-${sh.theme.key} st-${sh.theme.style} k-${page.kind}${dock ? " has-dock" : ""}${ovCover ? " ov-cover" : ""}`;
  return `<!doctype html><html lang="${escAttr(lang.code)}" dir="${lang.dir}"${sh.theme.numerals === "arab" && lang.code === "ar" ? ' data-nums="arab"' : ""}>${headHtml}<body class="${escAttr(bodyCls)}">` +
    `<a class="skip" href="#main">${escHtml(ui.skip)}</a>${header}<main id="main">${main.join("")}</main>${footer}${credit}${dock}${fab}` +
    (needs.form && !notFound ? `<script src="${escAttr(root)}assets/form.js" defer></script>` : "") +
    (needs.booking && !notFound ? `<script src="${escAttr(root)}assets/booking.js" defer></script>` : "") +
    (needs.ui && !notFound ? `<script src="${escAttr(root)}assets/ui.js" defer></script>` : "") +
    (withPx ? `<script src="${escAttr(root)}assets/px.js" defer></script>` : "") +
    (ga ? `<script src="${escAttr(root)}assets/an.js" defer></script>` : "") +
    `</body></html>\n`;
}

/**
 * The platform credit (owner decision 2026-12-02): "Powered by SYNAPSE · BondX Tech", outside the page tree, so no
 * node, style, theme, custom code or AI answer can remove or cover it. Only the platform console switches it per site
 * (`sites.settings.credit_footer`: on | light | off, default on).
 */
export const CREDIT_URL = "https://bondxtech.com";
function creditHtml(sh: Shared2, lang: Language): string {
  const mode = (sh.site.settings as { credit_footer?: string } | undefined)?.credit_footer;
  if (mode === "off") return "";
  const label = lang.code === "ar" ? "يعمل بـ SYNAPSE · BondX Tech" : "Powered by SYNAPSE · BondX Tech";
  return `<div class="credit${mode === "light" ? " light" : ""}"><a href="${CREDIT_URL}" rel="noopener" target="_blank" lang="${escAttr(lang.code)}">${escHtml(label)}</a></div>`;
}

/** One section's HTML as the published page holds it (editor canvas); null when it shows nothing. */
export function sectionPreview(sh: Shared2, page: PageV2, lang: Language, n: Node): string | null {
  setIconWeight(sh.theme.pack.icons);
  const { c } = makeCtx(sh, page, lang, false);
  const r: R2 = { c, sh, page, styled: sh.styled.get(page.slug) ?? new Set(), first: page.draft.sections[0]?.id ?? null, anchors: new Map() };
  r.codeSlug = "";
  if (sh.header && n.id === sh.header.id) return sectionHtml2(r, n, "div", "sc-hdr");
  if (sh.footer && n.id === sh.footer.id) return sectionHtml2(r, n, "div", "sc-ftr");
  r.codeSlug = undefined;
  return sectionHtml2(r, n);
}

/**
 * The editor canvas (spec 025 Phase B): the page as the visitor gets it, in parts the editor can patch one section at a
 * time: the site header and footer (global blocks of the home page, or the automatic header when the site has none),
 * the page's sections and the platform credit (outside the tree; the editor shows it locked). `only`: render just these
 * section ids (the others come back with `html: undefined`, the editor keeps its cached copy). Needs `opts.editor`.
 */
export function canvasParts(sh: Shared2, page: PageV2, lang: Language, only?: Set<string>): {
  chrome: "full" | "minimal" | "none"; header: string | null; headerAuto: boolean; footer: string | null; credit: string;
  sections: { id: string; html: string | null | undefined }[];
} {
  setIconWeight(sh.theme.pack.icons);
  const { c } = makeCtx(sh, page, lang, false);
  const r: R2 = { c, sh, page, styled: sh.styled.get(page.slug) ?? new Set(), first: page.draft.sections[0]?.id ?? null, anchors: new Map() };
  const chrome = chromeOf(page);
  r.codeSlug = "";
  let header: string | null = null, headerAuto = false, footer: string | null = null;
  if (chrome !== "none") {
    if (sh.header) header = sectionHtml2(r, sh.header, "div", "sc-hdr");
    else {
      headerAuto = true;
      header = `<div class="sc sc-hdr"><div class="in">${headerHtml(r, { logo: true, menu: "auto", call: true, langs: true })}</div></div>`;
    }
    if (sh.footer) footer = sectionHtml2(r, sh.footer, "div", "sc-ftr");
  }
  r.codeSlug = undefined;
  const sections = page.draft.sections.map((s) => {
    if (only && !only.has(s.id)) return { id: s.id, html: undefined };
    try {
      return { id: s.id, html: sectionHtml2(r, s) };
    } catch {
      return { id: s.id, html: null };
    }
  });
  return { chrome, header, headerAuto, footer, credit: creditHtml(sh, lang), sections };
}

export { PLAIN as _plain, resolveTheme };
