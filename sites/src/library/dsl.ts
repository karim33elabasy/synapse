// The authoring DSL of the design-language library (spec 026; guide: src/library/README.md). Designs are data: v2
// trees built from the primitives below, with ids assigned at the end (`withIds`). The helpers encode the ten design
// rules: start-aligned split / stacked headers, an eyebrow instead of a pill badge, one accent word per heading
// (`{accent:…}`), photo slots with a theme frame that fall back to an art plate, proof rows from real clinic data,
// lines before boxes. There is deliberately no gradient helper and no icon-card helper.

import type { I18n } from "../types.ts";
import type { Node, Style, StyleProps } from "../catalog.ts";
import type { Stock } from "../stock.ts";
import { PHOTO_ALT, PHOTOS } from "./photos.ts";
import { PROMISES } from "../honesty.ts";

export const T = (ar: string, en: string): I18n => ({ ar, en });
export type Item = Omit<Node, "id">;

export const el = (type: string, props: Record<string, unknown> = {}, style?: Style): Item =>
  ({ type, ...(Object.keys(props).length ? { props } : {}), ...(style ? { style } : {}) });
export const col = (children: Item[], style?: Style): Item => ({ type: "column", children: children as Node[], ...(style ? { style } : {}) });
export const row = (layout: string, cols: Item[], style?: Style): Item => ({ type: "row", props: { layout }, children: cols as Node[], ...(style ? { style } : {}) });
export const sec = (props: Record<string, unknown>, style: Style | undefined, rows: Item[]): Item =>
  ({ type: "section", props: { width: "boxed", ...props }, ...(style ? { style } : {}), children: rows as Node[] });
/** A style: desktop, then optional tablet / phone overrides; `extra` adds `anim`, `cls`… */
export const d = (p: StyleProps, t?: StyleProps, ph?: StyleProps, extra: Omit<Style, "desktop" | "tablet" | "phone"> = {}): Style =>
  ({ desktop: p, ...(t ? { tablet: t } : {}), ...(ph ? { phone: ph } : {}), ...extra });
export const cls = (c: Style["cls"], s: Style = {}): Style => ({ ...s, cls: c });

/** The id prefix of a library design (theme initial + 3 characters of its key's hash + `x`): the same in the library
 * and in a template that uses the design, so the SQL seed can reference the library row instead of repeating it. */
export function designPrefix(theme: string, key: string): string {
  let h = 2166136261;
  for (let i = 0; i < key.length; i++) h = Math.imul(h ^ key.charCodeAt(i), 16777619);
  return theme[0] + ((h >>> 0) % 46656).toString(36).padStart(3, "0") + "x";
}

/** Assigns ids `<prefix><n>` (base 36) depth first; ≤ 12 characters for prefixes up to 8. */
export function withIds(n: Item, prefix: string, counter = { i: 0 }): Node {
  const id = (prefix + (counter.i++).toString(36)).slice(0, 12);
  const out: Node = { id, type: n.type };
  if (n.props) out.props = structuredClone(n.props);
  if (n.style) out.style = structuredClone(n.style);
  if (n.children) out.children = n.children.map((c) => withIds(c as Item, prefix, counter));
  return out;
}

// ------------------------------------------------------------------------------------------------ type
/** The label over a heading; the theme draws it (a rule, «01 — الخدمات», caps or a sticker). */
export const eyebrow = (ar: string, en: string, num?: number) => el("eyebrow", { text: T(ar, en), ...(num ? { number: num } : {}) });
/** A heading. In the text, `{accent:word}` is the one accent word, `**…**` the second weight, a new line a break. */
export const h = (level: "h1" | "h2" | "h3", ar: string, en: string, style?: Style) => el("heading", { text: T(ar, en), level }, style);
export const p = (ar: string, en: string, style?: Style) => el("text", { text: T(ar, en) }, style);
export const lead = (ar: string, en: string, style?: Style) => p(ar, en, style ?? d({ fs: "lg", maxw: 620 }));
/** Fix round 3 (CRITIQUE3 P0-2): an item's explicit binding — `"ex"` (the template's example, editor-only until the
 * owner confirms it) or the fact / promise key(s) it needs (`"promise:sterile"`, `["whatsapp", "promise:follow_up"]`). */
export type Bind = "ex" | string | string[];
export const bindItem = <X extends Record<string, unknown>>(o: X, b?: Bind): X => (b === undefined ? o : b === "ex" ? { ...o, example: true } : { ...o, requires: b });
export const check = (items: ([string, string] | [string, string, Bind])[], two = false) =>
  el("list", { icon: "check-circle", items: items.map(([a, e, b]) => bindItem({ text: T(a, e) }, b)) }, two ? cls(["cols-2"]) : undefined);

/**
 * Fix round 3 (CRITIQUE3 P0-2): a list of the clinic's promises («وعود العيادة»). Each line is the catalogue's own label
 * for the clinic's vertical and renders only while the owner has that promise switched on; the clinic's other
 * switched-on promises and its own lines join it. With fewer than three live lines the list does not render at all
 * (no lonely item under a big heading) — pair its heading with `promiseHead`.
 */
export function promised(keys: string[], o: { icon?: string; cls?: Style["cls"] } = {}): Item {
  const items = keys.map((k) => {
    const d = PROMISES.find((x) => x.key === k);
    if (!d) throw new Error("unknown promise " + k);
    const v = d.by ? Object.fromEntries(Object.entries(d.by).map(([vk, t]) => [vk, { ...t }])) : undefined;
    return { text: { ...d.label, ...(v ? { v } : {}) }, requires: "promise:" + k };
  });
  return el("list", { icon: o.icon ?? "seal-check", items, promises: true, limit: Math.max(3, Math.min(8, keys.length + 2)) }, o.cls ? { cls: o.cls } : undefined);
}
/** The owner's own device / technology lines (`proof.equipment`): nothing until they type them. */
export const equipment = (): Item => el("list", { icon: "check-circle", equipment: true, items: [], requires: "equipment" });
/** A heading over a promise list: the claim (`promise`) only while the clinic has three promises on, else `neutral`. */
export function promiseHead(level: "h2" | "h3", neutral: [string, string], promise: [string, string]): Item {
  return el("heading", { level, text: T(neutral[0], neutral[1]), by_fact: { "promises:3": { text: T(promise[0], promise[1]) } } });
}

// ------------------------------------------------------------------------------------------------ actions
export const btn = (ar: string, en: string, link: string, variant = "primary", size = "lg") => ({ label: T(ar, en), link, variant, size });
/** The CTA pair: one filled button and WhatsApp (falls back to call / book when the clinic has no WhatsApp). */
export const ctas = (ar = "احجز موعدك", en = "Book a visit", second: [string, string] = ["كلّمنا واتساب", "WhatsApp us"]) =>
  el("buttons", { items: [btn(ar, en, "@book"), { ...btn(second[0], second[1], "@whatsapp", "outline") }], fallback: true });

// ------------------------------------------------------------------------------------------------ pictures
/**
 * A photo slot: a starter photo (key of starter-photos.json, `null` for none) or the clinic's own later; empty → the
 * theme's art plate. `ar` aspect, `mask` frame, `treat` grade. Alt text is required for a photo.
 */
export function photo(key: string | null, o: { ar?: StyleProps["ar"]; mask?: StyleProps["mask"]; treat?: StyleProps["treat"]; alt?: [string, string]; plate?: string; letter?: string; phoneAr?: StyleProps["ar"]; cls?: Style["cls"] } = {}): Item {
  const st: Stock | undefined = key ? PHOTOS[key] : undefined;
  if (key && !st) throw new Error("starter photo " + key);
  const alt = o.alt ? T(o.alt[0], o.alt[1]) : PHOTO_ALT[key ?? ""] ?? T("صورة توضيحية", "An illustrative photo");
  const props: Record<string, unknown> = { ...(st ? { stock: st, alt } : { decorative: true }), fit: "cover" };
  if (o.plate) props.plate = o.plate;
  if (o.letter) props.letter = T(o.letter, o.letter);
  const desk: StyleProps = { ...(o.ar ? { ar: o.ar } : {}), ...(o.mask ? { mask: o.mask } : {}), ...(o.treat ? { treat: o.treat } : {}) };
  return el("image", props, { desktop: desk, ...(o.phoneAr ? { phone: { ar: o.phoneAr } } : {}), ...(o.cls ? { cls: o.cls } : {}) });
}

/** Fix round 2 (photo policy): a slot that shows the clinic's OWN place or people (reception, branch, team, «our
 * clinic»): the starter photo is an editor stand-in only — on the published site the slot takes only a photo the clinic
 * uploaded, else it is dropped (`own`). Applies to every image in the item. */
export function own<X extends Item>(x: X): X {
  const walk = (n: Item): Item => ({ ...n, ...(n.type === "image" ? { props: { ...(n.props ?? {}), own: true } } : {}), ...(n.children ? { children: (n.children as Item[]).map(walk) as Node[] } : {}) });
  return walk(x) as X;
}

/** A photo slot that leads with the clinic's own doctor (the first uploaded portrait), else shows its own photo. */
export const atDoctor = (x: Item): Item => ({ ...x, props: { ...(x.props ?? {}), source: "doctor" } });

/**
 * The `steps` element (a visit or a treatment, step by step) from «Title: line (duration)» or «Title — line» pairs in
 * Arabic and English: a number, a bold title, a muted line and an optional duration. A pair without a separator is a
 * title only.
 */
export function stepsOf(items: ([string, string] | [string, string, Bind])[], layout: "vertical" | "horizontal" = "vertical", style?: Style): Item {
  const part = (s: string) => {
    const m = s.match(/^(.{1,70}?)(?:[:：]\s*| — )(.*?)(?:\s*\(([^()]{1,30})\))?$/);
    if (!m) return { t: s.trim(), x: "", d: "" };
    return { t: m[1].trim(), x: m[2].trim(), d: (m[3] ?? "").trim() };
  };
  return el("steps", { layout, items: items.map(([a, e, b]) => {
    const A = part(a), E = part(e);
    return bindItem({ title: T(A.t, E.t), ...(A.x ? { text: T(A.x, E.x || A.x) } : {}), ...(A.d ? { time: T(A.d, E.d || A.d) } : {}) }, b);
  }) }, style);
}

/** Ways to pay under an offer (text chips, no logos): valU, InstaPay, bank cards, cash — the clinic edits the list. */
export const payments = (items: [string, string][] = [["valU", "valU"], ["InstaPay", "InstaPay"], ["بطاقات بنكية", "Bank cards"], ["كاش", "Cash"]]) =>
  el("insurance", { variant: "payments", items: items.map(([a, e]) => ({ name: T(a, e) })) });

// ------------------------------------------------------------------------------------------------ clinic data
/** A proof row from real clinic data (doctors, services, branches); never invented numbers. */
export const proof = (kinds: string[] = ["doctors", "services", "branches"]) => el("stats", { variant: "proof", items: kinds.map((kind) => ({ kind })) });
export const statBand = (kinds: string[] = ["doctors", "services", "specialties", "branches"]) => el("stats", { variant: "band", items: kinds.map((kind) => ({ kind })) });

// ------------------------------------------------------------------------------------------------ section heads
/** Split header (rule 3): eyebrow + title at the start, intro (and an optional button) at the end. */
export function splitHead(eb: [string, string, number?], title: [string, string], intro?: [string, string], button?: Record<string, unknown>): Item {
  return row("7-5", [
    col([eyebrow(eb[0], eb[1], eb[2]), h("h2", title[0], title[1])], d({ gap: 4 })),
    col([...(intro ? [p(intro[0], intro[1])] : []), ...(button ? [el("button", button)] : [])], d({ valign: "end", gap: 4 })),
  ], d({ valign: "end", gap: 9 }));
}
/**
 * Fix round 3 (CRITIQUE3 P1-10, «services stutter»): a section without its own head — on an inner page whose page head
 * already says it. Columns holding only head pieces (eyebrow, heading, text) go; a row left with none goes; a row
 * that lost its head column becomes one column. Buttons in a head column move into the body.
 */
export function headless(x: Item): Item {
  const HEAD = new Set(["eyebrow", "heading", "text"]);
  const isHead = (c: Node) => c.type === "column" && (c.children ?? []).length > 0 && (c.children ?? []).every((k) => (HEAD.has(String(k.type)) && !(k.props as { requires?: unknown } | undefined)?.requires) || k.type === "button");
  const rows = (x.children ?? []).flatMap((r) => {
    if (r.type !== "row") return [r];
    const cols = r.children ?? [];
    const keep = cols.filter((c) => !isHead(c));
    if (keep.length === cols.length) return [r];
    if (!keep.length) return [];
    const btns = cols.filter(isHead).flatMap((c) => (c.children ?? []).filter((k) => k.type === "button"));
    const body = keep.length === 1 && btns.length ? [{ ...keep[0], children: [...(keep[0].children ?? []), ...btns] }] : keep;
    return [{ ...r, props: { ...(r.props ?? {}), layout: body.length === 1 ? "1" : (r.props as { layout?: string })?.layout }, children: body }];
  });
  return { ...x, children: rows as Node[] };
}
/** Fix round 4 (CRITIQUE4 P1-14): a section whose head keeps only its small eyebrow (no H2, no lead) — the spotlight
 * on a page whose hero already names the subject. A head column left with nothing goes. */
export function eyebrowOnly(x: Item): Item {
  const HEAD = new Set(["eyebrow", "heading", "text"]);
  const isHead = (c: Node) => c.type === "column" && (c.children ?? []).length > 0 && (c.children ?? []).every((k) => HEAD.has(String(k.type)) && !(k.props as { requires?: unknown } | undefined)?.requires);
  const rows = (x.children ?? []).flatMap((r) => {
    if (r.type !== "row") return [r];
    const cols = (r.children ?? []).map((c) => isHead(c) ? { ...c, children: (c.children ?? []).filter((k) => k.type === "eyebrow") } : c)
      .filter((c) => c.type !== "column" || (c.children ?? []).length);
    if (!cols.length) return [];
    return [{ ...r, props: { ...(r.props ?? {}), ...(cols.length !== (r.children ?? []).length ? { layout: cols.length === 1 ? "1" : (r.props as { layout?: string })?.layout } : {}) }, children: cols }];
  });
  return { ...x, children: rows as Node[] };
}
/** Fix round 6 (CRITIQUE6 P1-3): the section's H2 replaced (a section reused on a page where its own title would
 * repeat the page's H1 gets a title of its own instead of a lone eyebrow). */
export function retitle(x: Item, ar: string, en: string): Item {
  const swap = (n: Node): Node => {
    if (n.type === "heading" && (n.props as { level?: string } | undefined)?.level === "h2") {
      const { by_vertical: _bv, ...props } = (n.props ?? {}) as Record<string, unknown>;
      return { ...n, props: { ...props, text: T(ar, en) } } as Node;
    }
    return { ...n, ...(n.children ? { children: n.children.map(swap) } : {}) };
  };
  return swap(x as Node) as Item;
}
/** Stacked start header: eyebrow → title → lead. */
export const stackHead = (eb: [string, string, number?], title: [string, string], intro?: [string, string]) =>
  row("1", [col([eyebrow(eb[0], eb[1], eb[2]), h("h2", title[0], title[1]), ...(intro ? [lead(intro[0], intro[1])] : [])], d({ gap: 4, maxw: 760 }))]);

// ------------------------------------------------------------------------------------------------ site chrome
export const header = (o: Record<string, unknown> = {}) =>
  sec({}, { sticky: o.variant !== "overlay" }, [row("1", [col([el("header", { logo: true, menu: "auto", call: true, langs: true, cta: T("احجز موعد", "Book"), cta_link: "@book", ...o })])])]);
export const footer = (ar: string, en: string, o: Record<string, unknown> = {}) =>
  sec({}, undefined, [row("1", [col([el("footer", { text: T(ar, en), hours: true, ...o })])])]);

// ------------------------------------------------------------------------------------------------ honesty (fix round)
// The publish-time honesty layer (src/honesty.ts, CORE-NOTES.md § 1): sample content is badged in the editor and left
// out of the published page until the owner edits or confirms it; claims need their data; copy follows the vertical.
type Props = Record<string, unknown>;
const withProps = (n: Item, extra: Props): Item => ({ ...n, props: { ...(n.props ?? {}), ...extra } });
/** Sample content of the template (a price, a quote, a stat, a claim): badged «مثال» in the editor, not published. */
export const ex = (n: Item): Item => withProps(n, { example: true });
/** An editor-only note (never on the page): «ضع صور حالاتك هنا». */
export const hint = (ar: string, en: string): Item => el("text", { text: T(ar, en), hint: true });
/** Renders only when the clinic's data has every key (honesty.ts FACT_KEYS: rating, payments, instalments, portrait…). */
export const needs = (n: Item, keys: string | string[]): Item => withProps(n, { requires: keys });
/** Fix round 3 (P0-2): `n` reads `alt` (the claim) only while the clinic has `fact` (a promise or a data fact). */
export const orIf = (n: Item, fact: string, alt: [string, string]): Item =>
  withProps(n, { by_fact: { ...((n.props as Record<string, unknown>)?.by_fact as object ?? {}), [fact]: { text: T(alt[0], alt[1]) } } });
/** Fix round 4 (CRITIQUE4 P0-2): copy that names a treatment. `n` keeps its neutral text; it reads `alt` only while one
 * of the clinic's services is that treatment (`service:<tag>`, honesty.ts SERVICE_TAGS). */
export const ifSells = (n: Item, tag: string, alt: [string, string]): Item => orIf(n, "service:" + tag, alt);
/** Text overrides by fact, first met wins: `withFact(h(…), [["service:laser+prices", [ar, en]], ["service:laser", …]])`. */
export const withFact = (n: Item, list: [string, [string, string]][]): Item =>
  withProps(n, { by_fact: Object.fromEntries(list.map(([k, [a, e]]) => [k, { text: T(a, e) }])) });
/** The same for any props of a node (an offer's title, a form's title…). */
export const ifSellsProps = (n: Item, tag: string, over: Props): Item =>
  withProps(n, { by_fact: { ...((n.props as Record<string, unknown>)?.by_fact as object ?? {}), ["service:" + tag]: over } });
/** A list item (FAQ question, list line) that names a treatment: dropped on publish while the clinic does not sell it. */
export const sellsItem = <X extends Record<string, unknown>>(o: X, tag: string): X => ({ ...o, requires: "service:" + tag });
/** Renders only for these clinic verticals («!dental» = every vertical but dental). */
export const forVertical = (n: Item, verticals: string[]): Item => withProps(n, { vertical: verticals });
/** Prop overrides per clinic vertical (`other` = any vertical not listed): `byVertical(h(…), { derma: { text: T(…) } })`. */
export const byVertical = (n: Item, over: Record<string, Props>): Item => withProps(n, { by_vertical: over });
/** A text map with variants per vertical: `TV(["ابتسامتك", "Your smile"], { derma: ["بشرتك", "Your skin"] })`. */
export const TV = (base: [string, string], v: Record<string, [string, string]>) =>
  ({ ...T(base[0], base[1]), v: Object.fromEntries(Object.entries(v).map(([k, [a, e]]) => [k, T(a, e)])) }) as unknown as ReturnType<typeof T>;
