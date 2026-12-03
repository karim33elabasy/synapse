// Fix round 2 (critique P0-1, «landings sell from data»): the pieces every ad landing's first screen is built from.
//  · `sells(match)`: the page settings naming the service the page sells (a regex on the clinic's service names; the
//    owner picks the exact service in «إعدادات الصفحة → الخدمة اللي الصفحة بتبيعها»).
//  · `sellH1(base, priced)`: the H1. The base never claims a price; with the sold service's price shown, the priced
//    variant (which may say {price}) takes its place (`by_fact.sold_price`).
//  · `sellOffer(o)`: the price block — «يبدأ من {price} ج.م» from the clinic's own price of the sold service, plus the
//    owner's offer lines (was-price, until-date, instalments) only once the owner types them. The template's numbers are
//    an example (`offer_example`): badged «مثال» with «ده عرضي — عدّل الأرقام» in the editor, gone on publish. Without
//    a price it says «اعرف السعر في الكشف · كشف X ج.م» when the check-up has a price; WhatsApp and call sit under it.
//  · `sellPhoto(item)`: the hero's treatment photo, at most 220 px tall on a phone (class `sell-photo`).
import type { Item } from "./dsl.ts";
import { el, h, T } from "./dsl.ts";

type S = [string, string];

/** Fix round 3: the template's vertical travels with its keywords; `bundle` for a landing that sells several services
 * at one owner-set price (it never borrows one service's price). */
export const sells = (match: string, vertical: string, bundle = false): Record<string, unknown> =>
  ({ sells_match: match, sells_vertical: vertical, ...(bundle ? { sells_bundle: true } : {}) });

/**
 * Fix round 3 (CRITIQUE3 T4, «price once»): the H1 never carries a number. `base` holds without any data; once the page
 * sells a service (`sold`), `named` takes its place — built from the SOLD service's own name (`{service}`) and the
 * template's promise. The number lives in ONE price block (`sellOffer`).
 */
export function sellH1(base: S, named?: S, more: Record<string, S> = {}): Item {
  const n = h("h1", base[0], base[1]);
  // Fix round 4: the sold service's own name wins over the template's other variants.
  const all: Record<string, S> = { ...(named ? { sold: named } : {}), ...more };
  if (Object.keys(all).length) {
    for (const x of Object.values(all)) if (/\{price\}/.test(x.join(" "))) throw new Error("sellH1: no price in an H1 — " + x[0]);
    (n.props as Record<string, unknown>).by_fact = Object.fromEntries(Object.entries(all).map(([k, x]) => [k, { text: T(x[0], x[1]) }]));
  }
  return n;
}

export interface SellOffer { title?: S; price: number; old?: number; until?: string; inst?: S }
export const sellOffer = (o: SellOffer): Item => el("offer", {
  variant: "hero", sells: true, offer_example: true,
  ...(o.title ? { title: T(o.title[0], o.title[1]) } : {}), price: o.price, ...(o.old ? { old_price: o.old } : {}),
  ...(o.until ? { until: o.until } : {}), ...(o.inst ? { installments: T(o.inst[0], o.inst[1]) } : {}),
});

/** A hero photo slot: 16:9 on wide screens, a 220 px band on a phone. */
export const sellPhoto = (x: Item): Item => ({
  ...x,
  style: { ...(x.style ?? {}), desktop: { ...(x.style?.desktop ?? {}), ar: "16:9" }, phone: { ...(x.style?.phone ?? {}), ar: "16:9" }, cls: [...(x.style?.cls ?? []), "sell-photo"] },
});

/** The first H1 inside `x` reads `alt` only while the clinic has `fact` (`base` otherwise), e.g. a services page head
 * that promises prices only when the clinic shows them. */
export function factH1<X extends Item>(x: X, base: S, fact: string, alt: S): X {
  let done = false;
  const walk = (n: Item): Item => {
    if (!done && n.type === "heading" && (n.props as Record<string, unknown>)?.level === "h1") {
      done = true;
      return { ...n, props: { ...(n.props ?? {}), text: T(base[0], base[1]), by_fact: { [fact]: { text: T(alt[0], alt[1]) } } } };
    }
    return n.children ? { ...n, children: (n.children as Item[]).map(walk) as never } : n;
  };
  return walk(x) as X;
}
