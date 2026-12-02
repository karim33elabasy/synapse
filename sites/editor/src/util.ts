// Small helpers shared by the panels and the canvas.

import { NODES, richPlain } from "../../src/index.ts";
import type { Bp, I18n, Node } from "../../src/index.ts";
import type { UiLang } from "./i18n.ts";
import { getState } from "./state.ts";

export const BP_OF_WIDTH = (w: number): Bp => (w < 640 ? "phone" : w < 1024 ? "tablet" : "desktop");

/** The breakpoint the canvas shows (its width decides, as the page's media queries do). */
export function canvasBp(): Bp {
  const s = getState();
  return s.width ? BP_OF_WIDTH(s.width) : s.device;
}

export const typeLabel = (type: string, ui: UiLang) => NODES[type]?.label[ui] ?? type;

/** Text of a language map in `lang`, else the default language, else any. */
export function i18nText(v: unknown, lang: string, def: string): string {
  if (!v || typeof v !== "object") return typeof v === "string" ? v : "";
  const m = v as I18n;
  return m[lang] ?? m[def] ?? Object.values(m)[0] ?? "";
}

/** A short human name of a node: its type, and its own words when it has some ("عنوان · أهلًا بيك"). */
export function nodeName(n: Node, ui: UiLang, lang: string, def: string): string {
  const label = typeLabel(n.type, ui);
  const own = localName(n.id);
  if (own) return own;
  const p = n.props ?? {};
  const pickI18n = (...vs: unknown[]) => vs.find((v) => v && typeof v === "object" && !Array.isArray(v));
  let words = i18nText(pickI18n(p.text, p.label, p.title, p.menu), lang, def);
  // A section without a menu name is named by its first heading.
  if (!words && n.type === "section") {
    const first = (x: Node): Node | null => (x.type === "heading" ? x : (x.children ?? []).reduce<Node | null>((a, c) => a ?? first(c), null));
    words = i18nText(first(n)?.props?.text, lang, def);
  }
  const plain = richPlain(words).replace(/\s+/g, " ").trim();
  return plain ? `${label} · ${plain.length > 26 ? plain.slice(0, 25) + "…" : plain}` : label;
}

// Layer names are the editor's own (the page tree has no name field): kept in this browser per site.
const NAMES_KEY = "synapse-editor-names";
let names: Record<string, string> | null = null;
function loadNames(): Record<string, string> {
  if (names) return names;
  try {
    names = JSON.parse(localStorage.getItem(NAMES_KEY) ?? "{}") as Record<string, string>;
  } catch {
    names = {};
  }
  return names!;
}
export const localName = (id: string): string | undefined => loadNames()[id];
export function setLocalName(id: string, name: string): void {
  const n = loadNames();
  if (name.trim()) n[id] = name.trim().slice(0, 40);
  else delete n[id];
  try {
    localStorage.setItem(NAMES_KEY, JSON.stringify(n));
  } catch { /* memory only */ }
}

export const fmtBytes = (b: number, ui: UiLang) => {
  const mb = b / 1048576;
  const s = mb >= 10 ? mb.toFixed(0) : mb >= 1 ? mb.toFixed(1) : (b / 1024).toFixed(0);
  const unit = mb >= 1 ? (ui === "ar" ? "ميجا" : "MB") : (ui === "ar" ? "كيلو" : "KB");
  return `${s} ${unit}`;
};

export const isTyping = (t: EventTarget | null) => {
  const el = t as HTMLElement | null;
  if (!el || !el.tagName) return false;
  return /^(INPUT|TEXTAREA|SELECT)$/.test(el.tagName) || el.isContentEditable || !!el.closest?.(".cm-editor");
};

export const clamp = (v: number, a: number, b: number) => Math.max(a, Math.min(b, v));

/** Types edited in place on the canvas (double-click). */
export const INLINE_TYPES = new Set(["heading", "text", "button", "quote", "badge"]);
