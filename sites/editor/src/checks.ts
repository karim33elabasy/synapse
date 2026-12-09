// "Checks before publish" (spec 025 US10, T301): what the validator refuses (shown on the node) and what it allows but
// a careful owner fixes: pictures without a description, heading order, text hard to read on its background, empty or
// dead links, testimonials / before-after without consent, the page's weight, the Google description.

import { contrast, examplesIn, parseLink, previewPage, samplesIn, stocksIn } from "../../src/index.ts";
import { resolveTheme } from "../../src/theme.ts";
import type { Node, PageDraftV2, SchemaError } from "../../src/index.ts";
import type { Bundle } from "./api.ts";
import { fill } from "./i18n.ts";
import type { Strings } from "./i18n.ts";
import { STRINGS_C } from "./i18n_c.ts";
import { imageWeight, mediaSizes } from "./medialib.ts";

export interface Check {
  level: "error" | "warn";
  text: string;
  /** Node to select ("go to it"). */
  node?: string;
  /** Another page of the site (its errors block the autosave too). */
  page?: string;
  key: string;
}

/** The node an error path points at (`sections[2].children[0].props.alt` → that element's id). */
export function nodeOfPath(d: PageDraftV2 | undefined, path: string): string | null {
  if (!d) return null;
  const parts = path.match(/(header|footer|sections\[\d+\]|children\[\d+\])/g) ?? [];
  let cur: Node | undefined;
  let id: string | null = null;
  for (const p of parts) {
    if (p === "header" || p === "footer") cur = d[p];
    else {
      const i = Number(/\d+/.exec(p)![0]);
      cur = p.startsWith("sections") ? d.sections[i] : cur?.children?.[i];
    }
    if (!cur) break;
    id = cur.id;
  }
  return id;
}

/** Errors by node id (the canvas marks them, the inspector lists them). */
export function errorsByNode(d: PageDraftV2 | undefined, errs: SchemaError[] | undefined): Map<string, SchemaError[]> {
  const out = new Map<string, SchemaError[]>();
  for (const e of errs ?? []) {
    const id = nodeOfPath(d, e.path);
    if (!id) continue;
    out.set(id, [...(out.get(id) ?? []), e]);
  }
  return out;
}

function* walk(list: (Node | undefined)[]): Generator<Node> {
  for (const n of list) {
    if (!n) continue;
    yield n;
    yield* walk(n.children ?? []);
  }
}

const TOKENS = (b: Bundle) => {
  const t = resolveTheme(b.site.theme, b.data);
  const map: Record<string, string> = {
    primary: t.palette.primary, accent: t.palette.accent, text: t.colors.text, bg: t.colors.bg, surface: t.colors.surface, soft: t.colors.soft,
    white: "#ffffff", black: "#000000", muted: t.colors.muted ?? "#64748b", "on-primary": t.onPrimary, line: "#e2e8f0",
    success: t.colors.success, danger: t.colors.danger,
  };
  for (const s of t.swatches) map["sw-" + s.name] = s.hex;
  return map;
};
const hexOf = (v: unknown, tok: Record<string, string>) => (typeof v === "string" ? (/^#[0-9a-f]{6}$/i.test(v) ? v : tok[v]) : undefined);

export function runChecks(b: Bundle, pageId: string, working: Record<string, PageDraftV2>, errors: Record<string, SchemaError[]>, t: Strings, lang: string): Check[] {
  const out: Check[] = [];
  const page = b.pages.find((p) => p.id === pageId);
  const d = working[pageId];
  if (!page || !d) return out;
  const home = b.pages.find((p) => p.slug === "");
  const hd = home ? working[home.id] : undefined;
  // Validator errors (the page cannot be saved until they are fixed).
  for (const [i, e] of (errors[pageId] ?? []).entries()) {
    out.push({ level: "error", text: e.code === "alt_missing" ? t.chk_alt : fill(t.chk_invalid, { e: t.errCodes[e.code] ?? e.code }), node: nodeOfPath(d, e.path) ?? undefined, key: "v" + i });
  }
  if (home && home.id !== pageId) {
    for (const [i, e] of (errors[home.id] ?? []).entries()) {
      if (!/^(header|footer)/.test(e.path)) continue;
      out.push({ level: "error", text: fill(t.chk_invalid, { e: t.errCodes[e.code] ?? e.code }), node: nodeOfPath(hd, e.path) ?? undefined, key: "h" + i });
    }
  }
  // Other pages that cannot be saved yet (an edit there, or a paste of a block that collides).
  for (const p of b.pages) {
    if (p.id === pageId) continue;
    for (const [i, e] of (errors[p.id] ?? []).entries()) {
      if (home && p.id === home.id && /^(header|footer)/.test(e.path)) continue;
      const name = p.slug === "" ? t.home : (p.title[lang] ?? Object.values(p.title)[0] ?? p.slug);
      out.push({ level: "error", text: `${name}: ${fill(t.chk_invalid, { e: t.errCodes[e.code] ?? e.code })}`, page: p.id, node: nodeOfPath(working[p.id], e.path) ?? undefined, key: `o${p.id}${i}` });
    }
  }
  const nodes = [...walk([hd?.header, ...d.sections, hd?.footer])];
  // Headings: one H1, no skipped level.
  let prev = 0, h1 = 0;
  for (const n of walk(d.sections)) {
    if (n.type !== "heading") continue;
    const lv = Number(String(n.props?.level ?? "h2").slice(1)) || 2;
    if (lv === 1) h1++;
    if (prev && lv > prev + 1) out.push({ level: "warn", text: fill(t.chk_heading, { a: "H" + lv, b: "H" + prev }), node: n.id, key: "hd" + n.id });
    prev = lv;
  }
  if (h1 === 0 && d.sections.length) out.push({ level: "warn", text: t.chk_h1, key: "h1" });
  if (h1 > 1) out.push({ level: "warn", text: t.chk_h1many, key: "h1m" });
  // Contrast: a node's own text colour on its own (or its section's) background colour.
  const tok = TOKENS(b);
  for (const s of d.sections) {
    for (const n of walk([s])) {
      const st = n.style?.desktop;
      const bg = hexOf(st?.bg?.color, tok) ?? hexOf(n === s ? undefined : s.style?.desktop?.bg?.color, tok);
      let fg = hexOf(st?.color, tok);
      if (!fg && n === s && bg && !st?.bg?.img) fg = s.props?.tone === "dark" ? "#ffffff" : tok.text;
      if (!fg || !bg || st?.bg?.img) continue;
      const r = contrast(fg, bg);
      if (r < 3) out.push({ level: "warn", text: fill(t.chk_contrast, { r: r.toFixed(1) }), node: n.id, key: "c" + n.id });
    }
  }
  // Links: an action the clinic cannot take, a page that does not exist, an empty button link.
  const slugs = new Set(b.pages.map((p) => p.slug));
  const can = { "@call": !!(b.data.phone || b.data.branches.some((x) => x.phone)), "@whatsapp": !!b.data.whatsapp, "@map": b.data.branches.length > 0, "@book": true } as Record<string, boolean>;
  const dead = (v: unknown): boolean => {
    if (v === undefined || v === "") return true;
    const l = parseLink(v);
    if (!l) return true;
    if (l.kind === "action") return !can[l.action];
    if (l.kind === "page") return !slugs.has(l.slug);
    return false;
  };
  for (const n of nodes) {
    if (n.type === "image" && (n.props?.src || n.props?.stock) && n.props?.decorative !== true &&
      !(n.props?.alt && Object.values(n.props.alt as Record<string, string>).some((x) => String(x).trim()))) {
      out.push({ level: "warn", text: t.chk_alt, node: n.id, key: "alt" + n.id });
    }
    if (n.type === "button" && n.props?.fallback !== true && dead(n.props?.link)) out.push({ level: "warn", text: t.chk_link, node: n.id, key: "l" + n.id });
    if (n.type === "buttons") {
      const items = Array.isArray(n.props?.items) ? n.props!.items as Record<string, unknown>[] : [];
      if (n.props?.fallback !== true && items.some((it) => dead(it.link))) out.push({ level: "warn", text: t.chk_link, node: n.id, key: "l" + n.id });
    }
    if (n.type === "testimonials") {
      const items = Array.isArray(n.props?.items) ? n.props!.items as Record<string, unknown>[] : [];
      if (items.some((it) => it.consented !== true)) out.push({ level: "warn", text: t.chk_consent, node: n.id, key: "cs" + n.id });
    }
    if (n.type === "before_after") {
      const pairs = Array.isArray(n.props?.pairs) ? n.props!.pairs as Record<string, unknown>[] : [];
      if (pairs.some((it) => !it.consent)) out.push({ level: "warn", text: t.chk_consent, node: n.id, key: "cs" + n.id });
    }
  }
  // Google description.
  const ps = d.page ?? {};
  if (!(ps.seo_desc && Object.values(ps.seo_desc).some((x) => String(x).trim()))) out.push({ level: "warn", text: t.chk_seo, key: "seo" });
  // Weight of the page before images (HTML + CSS), as published.
  try {
    const pages = b.pages.map((p) => ({ slug: p.slug, kind: p.kind, title: p.title, draft: working[p.id] ?? p.draft }));
    const r = previewPage(b.site, pages, b.data, page.slug, lang, { languages: b.languages, pageCodes: b.page_codes, rootDomain: b.site.root_domain, media: mediaSizes(b.media) });
    const bytes = new TextEncoder().encode(r.html).length + new TextEncoder().encode(r.css).length;
    if (bytes > 200 * 1024 * 0.9) out.push({ level: bytes > 200 * 1024 ? "error" : "warn", text: fill(t.chk_size, { kb: Math.round(bytes / 1024) }), key: "size" });
  } catch { /* a draft being typed may not render for a moment */ }
  // Pictures (T303 / T306): a heavy one without phone sizes, a page whose pictures weigh a lot, a deleted picture.
  const tc = STRINGS_C[t.tabBuild === "Build" ? "en" : "ar"];
  const w = imageWeight(d, b.media);
  for (const f of w.files) {
    if (!f.known) out.push({ level: "warn", text: tc.chk_media_gone, key: "mg" + f.file });
    else if (!f.sized && f.bytes > 300 * 1024) out.push({ level: "warn", text: fill(tc.chk_img_heavy, { kb: Math.round(f.bytes / 1024) }), key: "mh" + f.file });
  }
  // Platform sample pictures (library designs) still on the page: the first node holding one is "go to it".
  const samples = samplesIn([hd?.header, d.sections, hd?.footer]);
  if (samples.length) {
    const first = nodes.find((n) => samplesIn({ p: n.props, s: n.style }).length);
    out.push({ level: "warn", text: fill(tc.samplesLeft, { n: samples.length }), node: first?.id, key: "smp" });
  }
  // Spec 026: starter photos (Unsplash, hotlinked) still on the page — the doctor replaces them with the clinic's own.
  // A photo with a person gets the clearer warning: a model must never pass for the clinic's doctor or patient.
  const stock = stocksIn([hd?.header, d.sections, hd?.footer]);
  if (stock.length) {
    const ar = t.tabBuild !== "Build";
    const first = nodes.find((n) => stocksIn({ p: n.props, s: n.style }).length);
    out.push({ level: "warn", node: first?.id, key: "stk",
      text: ar ? `${stock.length} صورة مبدئية من Unsplash لسه في الصفحة — بدّلها بصور العيادة الحقيقية` : `${stock.length} Unsplash starter photo(s) still on the page — replace them with the clinic's own` });
    const people = stock.filter((x) => x.people);
    if (people.length) {
      const pn = nodes.find((n) => stocksIn({ p: n.props, s: n.style }).some((x) => x.people));
      out.push({ level: "warn", node: pn?.id, key: "stkp",
        text: ar ? `صورة مبدئية فيها أشخاص (${people.length}): ممنوع تبان كأنها دكتور أو مريض في العيادة — بدّلها بصورة حقيقية قبل النشر` : `Starter photo with people (${people.length}): it must not look like the clinic's doctor or patient — replace it before publishing` });
    }
  }
  // Spec 026: example values from a template (offer prices, patient quotes, payers) the owner has not edited yet.
  const ex = examplesIn([hd?.header, ...d.sections, hd?.footer]);
  if (ex.length) {
    const ar = t.tabBuild !== "Build";
    out.push({ level: "warn", node: ex[0].id, key: "ex",
      text: ar ? `${ex.length} مثال من القالب (أسعار / آراء / أرقام) مش هيظهر على الموقع لحد ما تعدّله أو تأكّد إنه بتاعك` : `${ex.length} template example(s) (prices / reviews / numbers) will not show on the site until you edit them or confirm they are yours` });
  }
  if (w.phone > 2.5 * 1024 * 1024) out.push({ level: "warn", text: fill(tc.chk_img_total, { mb: (w.phone / 1048576).toFixed(1) }), key: "mt" });
  return out;
}
