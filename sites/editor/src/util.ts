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
export const INLINE_TYPES = new Set(["heading", "text", "button", "quote", "badge", "eyebrow"]);
/** Elements whose texts are edited in place part by part (the canvas marks each with `data-ed-f="<prop path>"`). */
export const PART_TYPES = new Set(["card", "list", "accordion", "tabs"]);
/** Parts that hold rich text (bold, links, lists): the others are one line of plain text. */
export const RICH_PARTS = /^(text|items\.\d+\.body)$/;

/**
 * Arrow-key movement between the buttons of a grid / tab list / chip row (one Tab stop for the group, then arrows):
 * Left / Right follow the reading direction, Up / Down move by a row in a grid, Home / End to the ends.
 */
export function rovingKeys(e: { key: string; currentTarget: Element; target: EventTarget | null; preventDefault(): void }, cols = 1): void {
  const items = [...e.currentTarget.querySelectorAll<HTMLElement>("button:not([disabled]),[role=tab]:not([disabled])")];
  const i = items.indexOf(e.target as HTMLElement);
  if (i < 0) return;
  const rtl = getComputedStyle(e.currentTarget).direction === "rtl";
  const step: Record<string, number> = {
    ArrowRight: rtl ? -1 : 1, ArrowLeft: rtl ? 1 : -1, ArrowDown: cols, ArrowUp: -cols, Home: -i, End: items.length - 1 - i,
  };
  if (!(e.key in step)) return;
  const j = Math.max(0, Math.min(items.length - 1, i + step[e.key]));
  e.preventDefault();
  items[j].focus();
}

// ------------------------------------------------------------------------------------------------ spec 030
const AR_LATIN: Record<string, string> = { "ا": "a", "أ": "a", "إ": "e", "آ": "a", "ٱ": "a", "ب": "b", "ت": "t", "ث": "th", "ج": "g", "ح": "h", "خ": "kh", "د": "d", "ذ": "z",
  "ر": "r", "ز": "z", "س": "s", "ش": "sh", "ص": "s", "ض": "d", "ط": "t", "ظ": "z", "ع": "a", "غ": "gh", "ف": "f", "ق": "q", "ك": "k", "ل": "l", "م": "m", "ن": "n",
  "ه": "h", "ة": "a", "و": "w", "ؤ": "o", "ي": "y", "ى": "a", "ئ": "e", "ء": "", "٠": "0", "١": "1", "٢": "2", "٣": "3", "٤": "4", "٥": "5", "٦": "6", "٧": "7", "٨": "8", "٩": "9" };
/** A page address from any title: Latin kept, Arabic letters written in Latin, the rest a hyphen (≤ 40). */
export function slugOf(title: string): string {
  const latin = [...title.toLowerCase().replace(/[\u064B-\u0652\u0640]/g, "")].map((ch) => AR_LATIN[ch] ?? ch).join("");
  return latin.replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "").slice(0, 40).replace(/-+$/, "");
}
/** A free slug: `base`, else `base-2`, `base-3`… (`page` when the title gives nothing). */
export function freeSlug(title: string, taken: (slug: string) => boolean): string {
  const base = slugOf(title) || "page";
  if (!taken(base)) return base;
  for (let n = 2; n < 500; n++) {
    const s = `${base.slice(0, 36)}-${n}`;
    if (!taken(s)) return s;
  }
  return base;
}
/**
 * What a person types as a link → a storable link: `www.x.com` gets https, a phone number becomes `tel:` (Egyptian
 * mobiles in E.164), an e-mail `mailto:`, `wa.me/…` https. Anything already valid is returned as it is.
 */
export function normaliseLink(raw: string): string {
  const v = raw.trim();
  if (!v || /^(https:\/\/|tel:|mailto:|#|\/|@)/i.test(v)) return v;
  if (/^http:\/\//i.test(v)) return "https://" + v.slice(7);
  if (/^[^\s@]+@[^\s@]+\.[a-z]{2,}$/i.test(v)) return "mailto:" + v;
  const digits = v.replace(/[\s().-]/g, "").replace(/[٠-٩]/g, (d) => String("٠١٢٣٤٥٦٧٨٩".indexOf(d)));
  if (/^\+?[0-9]{7,15}$/.test(digits)) {
    const d = digits.replace(/^00/, "+");
    return "tel:" + (/^01[0125][0-9]{8}$/.test(d) ? "+20" + d.slice(1) : d);
  }
  if (/^[a-z0-9-]+(\.[a-z0-9-]+)+(\/|$|\?)/i.test(v)) return "https://" + v;
  return v;
}
