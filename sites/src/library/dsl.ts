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
