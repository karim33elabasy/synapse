// Render context and text helpers shared by every section.

import type { I18n, Language, Page, Section, Site, SiteData } from "../types.ts";
import type { Ui } from "../i18n.ts";
import { pick } from "../i18n.ts";
import { escHtml, escParagraphs } from "../escape.ts";
import { pageDoctors } from "../honesty.ts";
import type { ResolvedTheme } from "../theme.ts";

export interface Ctx {
  site: Site;
  data: SiteData;
  page: Page;
  pages: Page[];
  /** Page language, the site's default language, and the site's languages in order. */
  lang: string;
  def: string;
  dir: "rtl" | "ltr";
  langs: Language[];
  ui: Ui;
  theme: ResolvedTheme;
  /** Link to a page of this site in a language (relative, or absolute for the 404 page). */
  href: (slug: string, lang?: string) => string;
  /** Prefix to the site root for assets (`""`, `"../"`, … or `"/"`). */
  root: string;
  /** Display phone, its `tel:` link, the WhatsApp number (E.164). */
  phone: string | null;
  tel: string | null;
  whatsapp: string | null;
  /** WhatsApp code of this page (`SP-XXXXXX`), from the input. */
  pageCode: string | null;
  preview: boolean;
  /** "Report this page" link. */
  report: string;
  minSeconds: number;
  /** Anchor of the first form section on this page, if any. */
  formAnchor: string | null;
  /** Link to a form on another page (home) when this page has none. */
  formHref: string | null;
}

export type SectionRenderer = (s: Section, c: Ctx, anchor: string) => string | null;

/** Plain text of a field in the page language with fallback and tokens expanded. */
export function txt(c: Ctx, map: unknown): string {
  const r = pick(map as I18n, c.lang, c.def);
  return expand(c, r.text).trim();
}

/** Escaped inline HTML of a field; marked with its own language when it fell back. */
export function html(c: Ctx, map: unknown, fallback = ""): string {
  const r = pick(map as I18n, c.lang, c.def);
  const s = expand(c, r.text).trim();
  if (!s) return fallback ? escHtml(fallback) : "";
  return wrapLang(c, r.lang, escHtml(s));
}

/** Escaped paragraphs of a multiline field. */
export function paras(c: Ctx, map: unknown): string {
  const r = pick(map as I18n, c.lang, c.def);
  const s = expand(c, r.text).trim();
  if (!s) return "";
  const body = escParagraphs(s);
  return r.lang !== c.lang ? `<div ${langAttrs(c, r.lang)}>${body}</div>` : body;
}

/** Clinic data text (a name map) with fallback, escaped. */
export function dataHtml(c: Ctx, map: I18n | null | undefined): string {
  const r = pick(map ?? undefined, c.lang, c.def);
  const s = r.text.trim();
  if (!s) return "";
  return wrapLang(c, r.lang, escHtml(s));
}

export function dataTxt(c: Ctx, map: I18n | null | undefined): string {
  return pick(map ?? undefined, c.lang, c.def).text.trim();
}

function langAttrs(c: Ctx, lang: string): string {
  const l = c.langs.find((x) => x.code === lang);
  const dir = l ? l.dir : lang === "ar" ? "rtl" : "ltr";
  return `lang="${escHtml(lang)}" dir="${dir}"`;
}

function wrapLang(c: Ctx, lang: string, inner: string): string {
  return lang !== c.lang ? `<span ${langAttrs(c, lang)}>${inner}</span>` : inner;
}

/** `{clinic}`, `{phone}`, `{branch}`, `{doctor}` (the featured, else the first doctor; «دكتورك» without one);
 * nothing else is expanded. */
export function expand(c: Ctx, s: string): string {
  if (!s.includes("{")) return s;
  return s.replace(/\{(clinic|phone|branch|doctor|price|service|consult)\}/g, (_, k: string) => {
    if (k === "clinic") return dataTxt(c, c.data.clinic.name);
    // Fix round 2: the service a landing sells (`page.sells`) and its real price; the clinic's check-up price.
    if (k === "price" || k === "service" || k === "consult") {
      const show = c.site.settings?.show_prices ?? c.data.show_prices ?? false;
      const sold = (c.page as unknown as { sold?: { name: Record<string, string>; price?: number | null } | null }).sold ?? null;
      // Fix round 4 (CRITIQUE4 P0-5): a headline takes the service's FAMILY name — «ليزر إزالة الشعر — منطقة صغيرة» reads
      // «ليزر إزالة الشعر» — so a template sentence that carries its own qualifier («لكل منطقة») never doubles it.
      if (k === "service") return sold ? serviceFamily(dataTxt(c, sold.name)) : "";
      const sv = k === "price" ? sold : c.data.services.find((x) => typeof x.price === "number" && x.price > 0 && /كشف|استشار|consult|check-?up|visit/i.test(dataTxt(c, x.name)));
      return show && sv && typeof sv.price === "number" && sv.price > 0 ? formatPriceShort(c, sv.price) : "";
    }
    if (k === "phone") return c.phone ?? "";
    if (k === "doctor") {
      // Fix round 5 (P0-B): on a service page, a doctor of that service only (else «دكتورك»).
      const pool = pageDoctors(c.data, (c.page as unknown as { draft?: { page?: unknown } }).draft?.page, c.data.doctors) ?? c.data.doctors;
      const d = pool.find((x) => x.featured) ?? pool[0];
      return (d && dataTxt(c, d.name)) || (c.lang === "ar" ? "دكتورك" : "your doctor");
    }
    return c.data.branches.length ? dataTxt(c, c.data.branches[0].name) : "";
  });
}

/** A service name without its variant: the part before « — », « – », « - », «(» or «،» (the whole name if that is empty). */
export function serviceFamily(name: string): string {
  const f = name.split(/\s+[—–-]\s+|\s*[(（]|،|\s*\|\s*/)[0].trim();
  return f.length >= 2 ? f : name.trim();
}

/** «350 ج.م» / "350 EGP" in the site's numerals. */
function formatPriceShort(c: Ctx, v: number): string {
  const cur = c.data.currency ? (c.ui.currency?.[c.data.currency] ?? c.data.currency) : "";
  const n = digits(c, v.toLocaleString("en-US"));
  return c.lang === "ar" ? `${n} ${cur}`.trim() : `${cur} ${n}`.trim();
}

/** Items chosen by a section: `"all"` or a list of ids in that order; unknown ids are skipped. */
export function chosen<T extends { id: string }>(all: T[], items: unknown): T[] {
  if (Array.isArray(items)) {
    const byId = new Map(all.map((x) => [x.id, x]));
    return items.map((id) => byId.get(String(id))).filter((x): x is T => !!x);
  }
  return all;
}

/** Section heading block (title + optional intro). */
export function head(c: Ctx, s: Section, fallbackTitle: string, level = 2): string {
  // Builder v2 widgets (`v2: true`) show a title only when the owner wrote one: the section around them has its own.
  const t = html(c, s.content.title, (s as { v2?: boolean }).v2 ? "" : fallbackTitle);
  const intro = paras(c, s.content.intro);
  if (!t && !intro) return "";
  return `<div class="head">${t ? `<h${level}>${t}</h${level}>` : ""}${intro ? `<div class="intro">${intro}</div>` : ""}</div>`;
}

/** Where a "book" button goes: the form on this page, else the home form, else null. */
export function bookHref(c: Ctx): string | null {
  return c.formAnchor ? "#" + c.formAnchor : c.formHref;
}

/** Spec 026: the site's numerals. Western digits (300) by default; Arabic-Indic (٣٠٠) when the owner chose them, on
 * Arabic pages only. Phone numbers are never converted (they stay as dialled, left to right). */
export function digits(c: Ctx, s: string): string {
  if (c.theme?.numerals !== "arab" || c.lang !== "ar") return s;
  return s.replace(/[0-9]/g, (d) => "٠١٢٣٤٥٦٧٨٩"[Number(d)]).replace(/,(?=[٠-٩])/g, "٬").replace(/\.(?=[٠-٩])/g, "٫");
}
