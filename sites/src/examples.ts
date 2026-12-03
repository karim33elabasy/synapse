// Example values of the library (spec 026 NEEDS, fix round honesty layer): a template's sample content — an offer's
// price, a patient quote, a payer, a stat, a date, any node or list item marked `example: true` — shows in the editor
// with a «مثال» badge and is NOT rendered on the published page until the owner edits it or confirms it as theirs
// («ده بتاعي»). Editor hints (`hint`) never publish; a node that `requires` clinic data the clinic does not have yet is
// left out until the data exists. The pre-publish panel lists all three with the reason.

import type { Node } from "./catalog.ts";
import { factKey } from "./honesty.ts";

export type ExampleKind = "price" | "quote" | "payer" | "sample" | "item" | "hint" | "needs";
export interface ExampleValue {
  id: string;
  kind: ExampleKind;
  label: string;
  /** The list item (index in its list prop) when the example is one item. */
  item?: number;
  /** The list prop that holds the item (`items`, `pairs`…). */
  list?: string;
  /** For `needs`: the missing data keys (honesty.ts FACT_KEYS). */
  missing?: string[];
}

/** The value fields of an offer: an edit to one of them makes the offer the owner's own (a countdown toggle does not). */
const VALUE_KEYS: Record<string, string[]> = {
  offer: ["price", "old_price", "title", "body", "installments", "sticker", "service", "until"],
};
/** Props that are about the honesty layer itself, never content. */
const META = new Set(["example", "hint", "requires", "vertical", "by_vertical", "by_fact", "collapse", "offer_example"]);

type Obj = Record<string, unknown>;
const isObj = (v: unknown): v is Obj => !!v && typeof v === "object" && !Array.isArray(v);
const isI18n = (v: unknown): v is Obj => isObj(v) && Object.entries(v).every(([k, x]) => typeof x === "string" || (k === "v" && isObj(x)));
const first = (v: unknown): string => {
  if (typeof v === "string") return v;
  if (isObj(v)) for (const [k, x] of Object.entries(v)) if (k !== "v" && typeof x === "string" && x.trim()) return x;
  return "";
};
const short = (s: string, n = 48) => (s.length > n ? s.slice(0, n) + "…" : s);
/** A one-line label of a node: its first text-like prop (title, text, label, value…), else its price. */
function labelOf(p: Obj): string {
  for (const k of ["title", "text", "label", "value", "name", "question", "tag", "body"]) {
    const t = first(p[k]).replace(/\{[a-z]+:([^}]*)\}/g, "$1").replace(/\s*\|\s*/g, " ").trim();
    if (t) return short(t);
  }
  return typeof p.price === "number" ? p.price.toLocaleString("en-US") : "";
}
const itemLabel = (it: Obj) => short(first(it.text) || first(it.name) || first(it.question) || first(it.label) || first(it.title) || String(it.value ?? ""));
const requiresOf = (p: Obj): string[] => (typeof p.requires === "string" ? [p.requires] : Array.isArray(p.requires) ? p.requires.filter((x): x is string => typeof x === "string") : []).map(factKey);
/** A section / row / column has no text of its own: it is named by its first heading or text inside. */
function deepLabel(n: Node): string {
  const own = labelOf((n.props ?? {}) as Obj);
  if (own) return own;
  for (const c of n.children ?? []) {
    const l = deepLabel(c);
    if (l) return l;
  }
  return "";
}

/**
 * Every example value still on these nodes (a page draft's header, sections and footer), in page order. With `facts`
 * (honesty.ts `siteFacts`), the nodes whose `requires` the clinic's data does not meet yet are listed too (`needs`).
 * `hints` lists the editor-only notes (they never publish).
 */
export function examplesIn(list: (Node | undefined)[], o: { facts?: Set<string>; hints?: boolean } = {}): ExampleValue[] {
  const out: ExampleValue[] = [];
  const walk = (n: Node | undefined) => {
    if (!n) return;
    const p = (n.props ?? {}) as Obj;
    // Fix round 2: a landing's example offer numbers (the offer itself stays; its price then comes from the service).
    if (p.offer_example === true && p.example !== true) {
      const price = typeof p.price === "number" ? p.price.toLocaleString("en-US") : "";
      out.push({ id: n.id, kind: "price", label: [first(p.title), price].filter(Boolean).join(" — ") });
    }
    if (p.example === true) {
      if (n.type === "offer") {
        const price = typeof p.price === "number" ? p.price.toLocaleString("en-US") : "";
        out.push({ id: n.id, kind: "price", label: [first(p.title), price].filter(Boolean).join(" — ") });
      } else out.push({ id: n.id, kind: "sample", label: deepLabel(n) });
      return; // the whole node is out; its items are not listed again
    }
    if (o.hints && p.hint !== undefined && p.hint !== false) out.push({ id: n.id, kind: "hint", label: labelOf(p) });
    if (o.facts) {
      const missing = requiresOf(p).filter((k) => !o.facts!.has(k));
      if (missing.length) out.push({ id: n.id, kind: "needs", label: deepLabel(n), missing });
    }
    for (const [k, v] of Object.entries(p)) {
      if (!Array.isArray(v) || META.has(k)) continue;
      v.forEach((it, i) => {
        if (!isObj(it) || it.example !== true) return;
        const kind: ExampleKind = n.type === "testimonials" ? "quote" : n.type === "insurance" ? "payer" : "item";
        out.push({ id: n.id, kind, label: itemLabel(it), item: i, list: k });
      });
    }
    for (const c of n.children ?? []) walk(c);
  };
  for (const n of list) walk(n);
  return out;
}

/** An edit changed this prop's content (a text or a number), not only a switch or a variant. */
const contentChanged = (a: unknown, b: unknown) => (typeof b === "number" || isI18n(b)) && JSON.stringify(a) !== JSON.stringify(b);

/**
 * The props after an edit (`next`), settled:
 * - the node's `example` flag goes when the owner changed its content (an offer: one of its value fields; any other
 *   node: a text or a number). Flags the edit sets itself are kept.
 * - an item's flag goes when that item's content changed (ticking a quote's consent does not count).
 * - a text the owner typed replaces the template's per-vertical variants of it (the `v` map of that text, and that
 *   prop in every `by_vertical` override), so what they typed is what publishes.
 */
export function settleExamples(type: string | undefined, prev: Obj, next: Obj, patch: Obj): Obj {
  let out = next;
  // The owner typed one of a landing offer's numbers: the offer is theirs («ده عرضي»).
  if (next.offer_example === true && !("offer_example" in patch) && VALUE_KEYS.offer.some((k) => k in patch && (contentChanged(prev[k], next[k]) || (typeof next[k] === "string" && next[k] !== prev[k])))) {
    out = { ...out };
    delete out.offer_example;
  }
  if (out.example === true && !("example" in patch)) {
    const keys = type && VALUE_KEYS[type] ? VALUE_KEYS[type] : Object.keys(patch).filter((k) => !META.has(k));
    if (keys.some((k) => k in patch && contentChanged(prev[k], next[k]))) {
      out = { ...out };
      delete out.example;
    }
  }
  for (const [k, v] of Object.entries(patch)) {
    if (META.has(k)) continue;
    if (Array.isArray(v) && Array.isArray(next[k])) {
      const before = Array.isArray(prev[k]) ? prev[k] as unknown[] : [];
      let changed = false;
      const items = (next[k] as unknown[]).map((it, i) => {
        if (!isObj(it) || it.example !== true) return it;
        const old = before[i];
        const strip = (x: unknown) => (isObj(x) ? JSON.stringify({ ...x, example: undefined, consented: undefined }) : "");
        if (isObj(old) && old.example === true && strip(old) === strip(it)) return it;
        const copy = { ...it };
        delete copy.example;
        changed = true;
        return copy;
      });
      if (changed) out = { ...out, [k]: items };
    }
    // The owner's text wins over the template's per-vertical variants.
    const typed = out[k];
    if (isI18n(typed) && isObj(typed.v) && contentChanged(prev[k], typed)) {
      const copy = { ...typed };
      delete copy.v;
      out = { ...out, [k]: copy };
    }
    if (isObj(out.by_fact) && contentChanged(prev[k], next[k])) {
      const bf: Obj = {};
      for (const [cond, over] of Object.entries(out.by_fact)) {
        if (!isObj(over)) continue;
        const rest = { ...over };
        delete rest[k];
        if (Object.keys(rest).length) bf[cond] = rest;
      }
      out = { ...out };
      if (Object.keys(bf).length) out.by_fact = bf;
      else delete out.by_fact;
    }
    if (isObj(out.by_vertical) && contentChanged(prev[k], next[k])) {
      const bv: Obj = {};
      for (const [vert, over] of Object.entries(out.by_vertical)) {
        if (!isObj(over)) continue;
        const rest = { ...over };
        delete rest[k];
        if (Object.keys(rest).length) bv[vert] = rest;
      }
      out = { ...out };
      if (Object.keys(bv).length) out.by_vertical = bv;
      else delete out.by_vertical;
    }
  }
  return out;
}

/** «ده بتاعي»: the owner confirms an example (a whole node, or one item of its list) as the clinic's own. */
export function confirmExample(props: Obj, at?: { list?: string; item?: number }): Obj {
  if (at?.list !== undefined && at.item !== undefined && Array.isArray(props[at.list])) {
    const items = (props[at.list] as unknown[]).map((it, i) => {
      if (i !== at.item || !isObj(it)) return it;
      const copy = { ...it };
      delete copy.example;
      return copy;
    });
    return { ...props, [at.list]: items };
  }
  const out = { ...props };
  delete out.example;
  delete out.offer_example;
  return out;
}
