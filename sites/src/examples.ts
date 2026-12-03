// Example values of the library (spec 026 NEEDS): a template's offer price, its patient quotes and its payers /
// payment methods are examples until the owner types the clinic's own. They carry `example: true` (on the offer, or
// on each item of testimonials / insurance); editing the value clears the flag, and the editor warns before publish
// while one is left («لسه فيه أسعار/آراء أمثلة»). The published page renders them as usual: a warning, never a block.

import type { Node } from "./catalog.ts";

export type ExampleKind = "price" | "quote" | "payer";
export interface ExampleValue { id: string; kind: ExampleKind; label: string; item?: number }

/** The value fields of each widget: an edit to one of them makes the value the owner's own. */
const VALUE_KEYS: Record<string, string[]> = {
  offer: ["price", "old_price", "title", "body", "installments", "sticker", "service"],
};

type Obj = Record<string, unknown>;
const isObj = (v: unknown): v is Obj => !!v && typeof v === "object" && !Array.isArray(v);
const first = (v: unknown): string => {
  if (typeof v === "string") return v;
  if (isObj(v)) for (const x of Object.values(v)) if (typeof x === "string" && x.trim()) return x;
  return "";
};

/** Every example value still on these nodes (a page draft's header, sections and footer), in page order. */
export function examplesIn(list: (Node | undefined)[]): ExampleValue[] {
  const out: ExampleValue[] = [];
  const walk = (n: Node | undefined) => {
    if (!n) return;
    const p = (n.props ?? {}) as Obj;
    if (n.type === "offer" && p.example === true) {
      const price = typeof p.price === "number" ? p.price.toLocaleString("en-US") : "";
      out.push({ id: n.id, kind: "price", label: [first(p.title), price].filter(Boolean).join(" — ") });
    }
    if ((n.type === "testimonials" || n.type === "insurance") && Array.isArray(p.items)) {
      p.items.forEach((it, i) => {
        if (!isObj(it) || it.example !== true) return;
        const label = n.type === "testimonials" ? first(it.text).slice(0, 48) + (first(it.text).length > 48 ? "…" : "") : first(it.name);
        out.push({ id: n.id, kind: n.type === "testimonials" ? "quote" : "payer", label, item: i });
      });
    }
    for (const c of n.children ?? []) walk(c);
  };
  for (const n of list) walk(n);
  return out;
}

/**
 * The props after an edit (`next`), with the example flags of what the owner changed cleared: an offer's flag when a
 * value field changed, an item's flag when that item's text / name changed. Flags the edit sets itself are kept.
 */
export function settleExamples(type: string | undefined, prev: Obj, next: Obj, patch: Obj): Obj {
  let out = next;
  if (type && VALUE_KEYS[type] && next.example === true && !("example" in patch)) {
    if (VALUE_KEYS[type].some((k) => k in patch && JSON.stringify(prev[k]) !== JSON.stringify(next[k]))) {
      out = { ...out };
      delete out.example;
    }
  }
  if ((type === "testimonials" || type === "insurance") && Array.isArray(next.items) && "items" in patch) {
    const before = Array.isArray(prev.items) ? prev.items : [];
    const items = (next.items as unknown[]).map((it, i) => {
      if (!isObj(it) || it.example !== true) return it;
      const old = before[i];
      const strip = (x: unknown) => (isObj(x) ? JSON.stringify({ ...x, example: undefined, consented: undefined }) : "");
      if (isObj(old) && old.example === true && strip(old) === strip(it)) return it;
      const copy = { ...it };
      delete copy.example;
      return copy;
    });
    out = { ...out, items };
  }
  return out;
}
