// v1 → v2 upgrade (spec 025): a pure function from a v1 page draft (`{v: 1, sections}`) to a builder v2 draft
// (`{schema: 2, …}`) that renders with the same meaning: same texts, same clinic data widgets, same buttons and their
// fallbacks, same anchors and menu, same per-screen settings where v2 has them. Old drafts are upgraded on read (the
// renderer, the editor's compatibility layer) and saved as v2 by the editor. Same input → same output (ids are derived
// from the v1 ids, no random values).

import type { I18n, Page, PageDraft, Section } from "./types.ts";
import type { Node, PageDraftV2, Style, StyleProps } from "./catalog.ts";
import { richEscape } from "./rich.ts";

/** v1 section types that had a menu link (render.ts NAV_TYPES). */
const NAV = ["services", "doctors", "hours", "offer", "faq", "form", "booking"];
const BOOK_LABEL: I18n = { ar: "اطلب موعدًا", en: "Request a visit" };
const DEFAULT_TITLES: Record<string, I18n> = {
  services: { ar: "الخدمات", en: "Services" }, doctors: { ar: "الأطباء", en: "Doctors" }, hours: { ar: "المواعيد", en: "Hours" },
  form: { ar: "اطلب موعدًا", en: "Request a visit" }, booking: { ar: "احجز موعدك", en: "Book a visit" },
};
const WIDGETS = ["services", "doctors", "hours", "offer", "faq", "form", "booking", "whatsapp", "contact", "gallery", "testimonials", "before_after", "footer"];

export const isV2 = (d: unknown): d is PageDraftV2 => !!d && typeof d === "object" && (d as { schema?: unknown }).schema === 2;

/** Short deterministic id from a seed: `[a-z0-9]`, ≤ 12 characters, unique within a page in practice (checked). */
export function nid(seed: string): string {
  let h1 = 0x811c9dc5, h2 = 0x9e3779b1;
  for (let i = 0; i < seed.length; i++) {
    const c = seed.charCodeAt(i);
    h1 = Math.imul(h1 ^ c, 16777619) >>> 0;
    h2 = Math.imul(h2 ^ c, 2246822519) >>> 0;
  }
  return ("n" + h1.toString(36) + h2.toString(36)).slice(0, 10);
}

function cutMap(m: unknown, n: number): I18n | undefined {
  if (!m || typeof m !== "object") return undefined;
  const out: I18n = {};
  for (const [k, v] of Object.entries(m as Record<string, unknown>)) {
    if (typeof v !== "string") continue;
    const one = v.replace(/\s+/g, " ").trim();
    if (!one) continue;
    const cps = [...one];
    out[k] = cps.length <= n ? one : cps.slice(0, n - 1).join("").trimEnd() + "…";
  }
  return Object.keys(out).length ? out : undefined;
}

const hasText = (m: unknown) => !!m && typeof m === "object" && Object.values(m as Record<string, unknown>).some((v) => typeof v === "string" && v.trim() !== "");

function richOf(m: unknown): I18n | undefined {
  if (!m || typeof m !== "object") return undefined;
  const out: I18n = {};
  for (const [k, v] of Object.entries(m as Record<string, unknown>)) if (typeof v === "string") out[k] = richEscape(v);
  return out;
}

/** v1 per-breakpoint settings → v2 style. */
function styleOf(s: Section): Style | undefined {
  const st = s.settings;
  if (!st) return undefined;
  const out: Style = {};
  const pad = { s: 6, m: 8, l: 10 } as const; // SPACE steps: 32 / 48 / 80 px (v1 s / m / l)
  for (const [from, to] of [["desktop", "desktop"], ["tablet", "tablet"], ["mobile", "phone"]] as const) {
    const v = st[from];
    if (!v) continue;
    const p: StyleProps = {};
    if (v.hidden) p.hide = true;
    if (v.space) p.pt = p.pb = pad[v.space];
    if (v.text) p.fs = v.text === "s" ? "sm" : v.text === "l" ? "lg" : "md";
    if (v.cols) p.cols = v.cols;
    if (v.align) p.align = v.align;
    if (Object.keys(p).length) out[to] = p;
  }
  return Object.keys(out).length ? out : undefined;
}

function wrap(id: string, items: Node[], props: Record<string, unknown>, style?: Style, layout = "1", cols?: Node[][], colStyle?: Style): Node {
  const columns = (cols ?? [items]).map((kids, i) => ({ id: nid(`${id}/c${i}`), type: "column", children: kids, ...(i === 0 && colStyle ? { style: colStyle } : {}) }));
  const row: Node = { id: nid(`${id}/r0`), type: "row", props: { layout }, children: columns };
  return { id, type: "section", props, ...(style ? { style } : {}), children: [row] };
}

function heroItems(s: Section, landing: boolean): { main: Node[]; side: Node[] } {
  const c = s.content;
  const id = s.id;
  const main: Node[] = [];
  const titleHasClinic = hasText(c.title) && Object.values(c.title as I18n).some((t) => t.includes("{clinic}"));
  if (!titleHasClinic) main.push({ id: nid(`${id}/eyebrow`), type: "badge", props: { text: { ar: "{clinic}", en: "{clinic}" }, tone: "soft" } });
  main.push({ id: nid(`${id}/h1`), type: "heading", props: { text: hasText(c.title) ? c.title : { ar: "{clinic}", en: "{clinic}" }, level: "h1" } });
  if (hasText(c.subtitle)) main.push({ id: nid(`${id}/sub`), type: "text", props: { text: richOf(c.subtitle) }, style: { desktop: { fs: "lg", color: "muted" } } });
  const kind = c.button === "call" ? "@call" : c.button === "whatsapp" ? "@whatsapp" : "@book";
  const first: Record<string, unknown> = { link: kind, variant: "primary", size: "lg" };
  if (hasText(c.button_label)) first.label = c.button_label;
  const second = { link: kind === "@call" ? "@whatsapp" : "@call", variant: "outline", size: "lg" };
  main.push({ id: nid(`${id}/btns`), type: "buttons", props: { items: [first, second], fallback: true }, style: { desktop: { mt: 5 } } });
  const side: Node[] = [];
  if (typeof c.image === "string") {
    side.push({ id: nid(`${id}/img`), type: "image", props: { src: c.image, decorative: true, w: 640, h: 480, ratio: "4:3", fit: "cover" }, style: { desktop: { r: "lg" } } });
  } else if (!landing) {
    side.push({ id: nid(`${id}/stats`), type: "stats", props: { logo: true, card: true, items: [{ kind: "doctors" }, { kind: "services" }, { kind: "branches" }], animate: false } });
  }
  return { main, side };
}

function sectionOf(s: Section, anchor: string, landing: boolean, theme: string): Node | null {
  const style = styleOf(s);
  const props: Record<string, unknown> = { anchor };
  if (NAV.includes(s.type) && anchor === s.type.replace(/_/g, "-")) {
    const label = cutMap(s.content.title, 28) ?? ((s.type === "form" || s.type === "booking") ? BOOK_LABEL : undefined);
    if (label) props.menu = label;
  }
  if (s.type === "hero") {
    const { main, side } = heroItems(s, landing);
    // The v1 hero's look per layout family: classic / landing = soft tint fading to the page, bold = brand gradient.
    const bg = theme === "bold"
      ? { grad: { from: "primary", to: "accent", angle: 135 } }
      : { grad: { from: "soft", to: "bg", angle: 180 } };
    const st: Style = { ...(style ?? {}), desktop: { pt: 9, pb: 9, bg, ...(style?.desktop ?? {}) } };
    if (theme === "bold") props.tone = "dark";
    if (landing) return wrap(s.id, main, props, { ...st, desktop: { ...st.desktop, align: "center" } }, "1", undefined, { desktop: { maxw: 880 } });
    return wrap(s.id, main, props, st, side.length ? "2-1" : "1", side.length ? [main, side] : undefined, { desktop: { valign: "center" } });
  }
  if (s.type === "text") {
    const items: Node[] = [];
    if (hasText(s.content.title)) items.push({ id: nid(`${s.id}/h`), type: "heading", props: { text: s.content.title, level: "h2" } });
    if (hasText(s.content.body)) items.push({ id: nid(`${s.id}/t`), type: "text", props: { text: richOf(s.content.body) }, style: { desktop: { fs: "lg" } } });
    if (!items.length) return null;
    return wrap(s.id, items, props, style, "1", undefined, { desktop: { maxw: 768 } });
  }
  if (!WIDGETS.includes(s.type)) return null;
  // The widget keeps the v1 content as its props (same fields, same HTML inside).
  const w: Node = { id: nid(`${s.id}/w`), type: s.type, props: structuredClone(s.content) };
  // v1 showed a default title when the owner left it empty; v2 widgets show only the owner's: keep the v1 one.
  if (DEFAULT_TITLES[s.type] && !hasText(s.content.title)) w.props!.title = DEFAULT_TITLES[s.type];
  return wrap(s.id, [w], props, style);
}

/** Anchors as the v1 renderer gave them: the type for the first section of a type, `s-<id>` for the others. */
function v1Anchors(sections: Section[]): Map<string, string> {
  const seen = new Set<string>();
  const out = new Map<string, string>();
  for (const s of sections) {
    const t = s.type.replace(/_/g, "-");
    if (!seen.has(s.type)) {
      seen.add(s.type);
      out.set(s.id, t);
    } else out.set(s.id, "s-" + s.id);
  }
  return out;
}

/**
 * One v1 page draft → v2. `home`: the page is the home page (it then carries the site header, and its v1 footer
 * becomes the site footer). `homeHasFooter`: a non-home page drops its own v1 footer (the site footer shows instead).
 */
export function upgradeDraft(d: PageDraft, o: { home: boolean; landing?: boolean; homeHasFooter?: boolean; style?: string } = { home: false }): PageDraftV2 {
  if (isV2(d)) return d;
  const sections = Array.isArray(d?.sections) ? d.sections : [];
  const anchors = v1Anchors(sections);
  const out: PageDraftV2 = { schema: 2, sections: [] };
  for (const s of sections) {
    if (!s || typeof s !== "object") continue;
    if (s.type === "footer") {
      if (o.home && !out.footer) {
        out.footer = wrap(s.id, [{ id: nid(`${s.id}/w`), type: "footer", props: structuredClone(s.content) }], {}, styleOf(s));
        continue;
      }
      if (!o.home && o.homeHasFooter) continue;
    }
    const n = sectionOf(s, anchors.get(s.id) ?? "s-" + s.id, !!o.landing, o.style ?? "classic");
    if (n) out.sections.push(n);
  }
  if (o.home) {
    out.header = wrap("hdr", [{ id: nid("hdr/w"), type: "header", props: { logo: true, menu: "auto", call: true, langs: true } }], {}, { sticky: true });
  }
  return out;
}

/** Every page of a site → v2 (the home page decides where the footer lives). */
export function upgradePages<P extends { slug: string; kind: string; draft: unknown }>(pages: P[], style?: string): (P & { draft: PageDraftV2 })[] {
  const home = pages.find((p) => p.slug === "");
  const homeDraft = home?.draft as PageDraft | PageDraftV2 | undefined;
  const homeHasFooter = !!homeDraft && (isV2(homeDraft) ? !!homeDraft.footer : (homeDraft.sections ?? []).some((s) => s?.type === "footer"));
  return pages.map((p) => ({
    ...p,
    draft: isV2(p.draft) ? p.draft : upgradeDraft(p.draft as PageDraft, {
      home: p.slug === "",
      landing: p.kind === "landing" || style === "landing",
      homeHasFooter,
      style,
    }),
  }));
}

export type { Page };
