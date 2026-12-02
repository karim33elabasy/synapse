// A small builder for v2 trees used by the section library and the templates (data only; ids assigned at the end).

import type { I18n } from "../types.ts";
import type { Node, Style, StyleProps } from "../catalog.ts";

export const T = (ar: string, en: string): I18n => ({ ar, en });
export type Item = Omit<Node, "id">;

export const el = (type: string, props: Record<string, unknown> = {}, style?: Style): Item =>
  ({ type, ...(Object.keys(props).length ? { props } : {}), ...(style ? { style } : {}) });
export const col = (children: Item[], style?: Style): Item => ({ type: "column", children: children as Node[], ...(style ? { style } : {}) });
export const row = (layout: string, cols: Item[], style?: Style): Item => ({ type: "row", props: { layout }, children: cols as Node[], ...(style ? { style } : {}) });
export const sec = (props: Record<string, unknown>, style: Style | undefined, rows: Item[]): Item =>
  ({ type: "section", props: { width: "boxed", ...props }, ...(style ? { style } : {}), children: rows as Node[] });
export const d = (p: StyleProps, t?: StyleProps, ph?: StyleProps): Style => ({ desktop: p, ...(t ? { tablet: t } : {}), ...(ph ? { phone: ph } : {}) });

/** Assigns ids `<prefix><n>` (base 36) depth first; ≤ 12 characters for prefixes up to 8. */
export function withIds(n: Item, prefix: string, counter = { i: 0 }): Node {
  const id = (prefix + (counter.i++).toString(36)).slice(0, 12);
  const out: Node = { id, type: n.type };
  if (n.props) out.props = structuredClone(n.props);
  if (n.style) out.style = structuredClone(n.style);
  if (n.children) out.children = n.children.map((c) => withIds(c as Item, prefix, counter));
  return out;
}

// Common pieces ------------------------------------------------------------------------------------------------
export const eyebrow = (ar: string, en: string, tone = "soft") => el("badge", { text: T(ar, en), tone });
export const h = (level: string, ar: string, en: string, style?: Style) => el("heading", { text: T(ar, en), level }, style);
export const p = (ar: string, en: string, style?: Style) => el("text", { text: T(ar, en) }, style);
export const lead = (ar: string, en: string) => p(ar, en, d({ fs: "lg", color: "muted" }));
export const bookBtns = (ar = "احجز موعدك", en = "Book a visit", second = "@whatsapp", variant2 = "outline") =>
  el("buttons", { items: [{ label: T(ar, en), link: "@book", variant: "primary", size: "lg" }, { link: second, variant: variant2, size: "lg" }], fallback: true });
/** A section heading block: small eyebrow, title, intro, centred. */
export const head = (e: [string, string] | null, t: [string, string], intro?: [string, string]) =>
  col([...(e ? [eyebrow(e[0], e[1])] : []), h("h2", t[0], t[1]), ...(intro ? [lead(intro[0], intro[1])] : [])], d({ align: "center", maxw: 720, gap: 4 }));

// Library refresh pieces ---------------------------------------------------------------------------------------
import { SAMPLES, samplePath } from "../samples.ts";

export const GRAD = (from: string, to: string, angle = 135) => ({ grad: { from, to, angle } });
/** A platform sample picture (src/samples.ts) the owner replaces; its own size and a neutral description. */
export const pic = (name: keyof typeof SAMPLES, ratio = "4:3", style?: Style) =>
  el("image", { src: samplePath(name), alt: SAMPLES[name].alt, w: SAMPLES[name].w, h: SAMPLES[name].h, ratio, fit: "cover" }, style ?? d({ r: "xl" }));
/** A background picture (sample) with an overlay colour and opacity. */
export const bgPic = (name: keyof typeof SAMPLES, overlay = "black", ov = 50, fy = 50) => ({ img: samplePath(name), overlay, ov, fy });
/** A card with an icon: title and text as [Arabic, English]. */
export const card = (icon: string, title: [string, string], text: [string, string], style?: Style, image?: keyof typeof SAMPLES) =>
  el("card", { ...(image ? { image: samplePath(image), alt: SAMPLES[image].alt } : { icon }), title: T(title[0], title[1]), text: T(text[0], text[1]) }, style);
export const check = (...items: [string, string][]) => el("list", { icon: "check", items: items.map(([a, e]) => ({ text: T(a, e) })) });
export const btn = (ar: string, en: string, link: string, variant = "primary", size = "lg") => ({ label: T(ar, en), link, variant, size });
