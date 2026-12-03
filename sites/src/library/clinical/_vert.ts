// Fix round (critique P0-3…P0-5, P1-3): honesty and vertical helpers shared by the five theme folders. They write the
// common props of the core honesty layer (src/honesty.ts, CORE-NOTES § 1): `example`, `hint`, `requires`, `vertical`,
// `by_vertical` on any node and `v` on any text map. Neutral copy is the base; a clinic's vertical picks its variant.
import type { I18n } from "../../types.ts";
import type { Item } from "../dsl.ts";
import { el, h, p, T } from "../dsl.ts";
import { PHOTO_ALT, PHOTOS } from "../photos.ts";

export type V = "dental" | "derma" | "pediatrics" | "physio" | "eye" | "ivf" | "general" | "polyclinic" | "other";
export type VMap = Partial<Record<V, [string, string]>>;

/** A text map with vertical variants (`v`). */
export function vt(ar: string, en: string, v: VMap = {}): I18n {
  const out = T(ar, en) as I18n & { v?: Record<string, I18n> };
  const ks = Object.entries(v) as [V, [string, string]][];
  if (ks.length) out.v = Object.fromEntries(ks.map(([k, [a, e]]) => [k, T(a, e)]));
  return out;
}
/** A heading / paragraph whose copy follows the clinic's vertical. */
export const vh = (level: "h1" | "h2" | "h3", base: [string, string], v: VMap = {}, style?: Item["style"]) => {
  const x = h(level, base[0], base[1], style);
  (x.props as Record<string, unknown>).text = vt(base[0], base[1], v);
  return x;
};
export const vp = (base: [string, string], v: VMap = {}, style?: Item["style"]) => {
  const x = p(base[0], base[1], style);
  (x.props as Record<string, unknown>).text = vt(base[0], base[1], v);
  return x;
};

const set = (x: Item, k: string, val: unknown): Item => ({ ...x, props: { ...(x.props ?? {}), [k]: val } });
/** Sample content of the template: shown (badged) in the editor, dropped on the published page until confirmed. */
export const ex = (x: Item): Item => set(x, "example", true);
/** Render only when the clinic's data has every key (rating, payments, instalments, offer, portrait, doctors:2…). */
export const needs = (x: Item, keys: string | string[]): Item => set(x, "requires", keys);
/** Render only for these verticals («!x» = all but x). */
export const only = (x: Item, vs: string[]): Item => set(x, "vertical", vs);
/** Prop overrides per vertical (shallow merge; `other` = any vertical not listed). */
export const byV = (x: Item, m: Partial<Record<V, Record<string, unknown>>>): Item => set(x, "by_vertical", m);
/** An editor-only authoring note (never on the published page). */
export const note = (ar: string, en: string): Item => el("text", { text: T(ar, en), hint: true });

/** The stock reference + alt of a manifest photo, as image props. */
export function stockProps(id: string): Record<string, unknown> {
  const st = PHOTOS[id];
  if (!st) throw new Error("starter photo " + id);
  return { stock: st, alt: PHOTO_ALT[id] ?? T("صورة توضيحية", "An illustrative photo") };
}
/** A photo slot (already built) that swaps its starter photo by the clinic's vertical. */
export function vphoto(x: Item, m: Partial<Record<V, string>>): Item {
  return byV(x, Object.fromEntries(Object.entries(m).map(([k, id]) => [k, stockProps(id!)])) as Record<V, Record<string, unknown>>);
}
