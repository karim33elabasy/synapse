// Bold kit (spec 026): the small helpers the Bold designs share — the theme's starter photos (src/library/bold/photos.json,
// merged into starter-photos.json by the integrator; until then they are resolved here), the before / after art plate
// pair, the fine-print line and the example-price note. Built only from the dsl primitives; no new node types.
import type { StyleProps } from "../../catalog.ts";
import type { Stock } from "../../stock.ts";
import type { Item } from "../dsl.ts";
import { T, col, d, el, eyebrow, hint, p, photo as dslPhoto, row } from "../dsl.ts";
import { PHOTOS } from "../photos.ts";
import local from "./photos.json" with { type: "json" };

interface Row { id: string; author: string; author_url: string; source_url: string; url: string; w: number; h: number; people: boolean; alt: { ar: string; en: string } }
const LOCAL = new Map((local.photos as Row[]).map((x) => [x.id, x]));

type PhotoOpts = Parameters<typeof dslPhoto>[1] & { tabletAr?: StyleProps["ar"] };

/**
 * A photo slot with a Bold starter photo (or a shared one); `null` → the theme's art plate. `tabletAr` crops it for
 * 640–1023px, where two-column rows stack and a portrait photo would otherwise fill the whole tablet screen.
 */
export function photo(key: string | null, o: PhotoOpts = {}): Item {
  const it = photoBase(key, o);
  return o.tabletAr ? { ...it, style: { ...it.style, tablet: { ...it.style?.tablet, ar: o.tabletAr } } } : it;
}

function photoBase(key: string | null, o: PhotoOpts): Item {
  if (!key || PHOTOS[key] || !LOCAL.has(key)) return dslPhoto(key, o);
  const x = LOCAL.get(key)!;
  const st: Stock = { provider: "unsplash", id: x.id, url: x.url, author: x.author, author_url: x.author_url, source_url: x.source_url, w: x.w, h: x.h, ...(x.people ? { people: true } : {}) };
  const alt = o.alt ? T(o.alt[0], o.alt[1]) : T(x.alt.ar, x.alt.en);
  const desk: StyleProps = { ...(o.ar ? { ar: o.ar } : {}), ...(o.mask ? { mask: o.mask } : {}), ...(o.treat ? { treat: o.treat } : {}) };
  return el("image", { stock: st, alt, fit: "cover", ...(o.plate ? { plate: o.plate } : {}) }, { desktop: desk, ...(o.phoneAr ? { phone: { ar: o.phoneAr } } : {}), ...(o.cls ? { cls: o.cls } : {}) });
}

/** The label over a heading on the dark band (the theme's sticker eyebrow is ink-on-ink there; see NEEDS.md). */
export const label = (ar: string, en: string) => p(ar, en, d({ fs: "sm", fw: 800 }));

/** A Bold starter photo as an offer's own picture (`stock` + `alt` props of the offer widget). */
export function offerPhoto(key: string): Record<string, unknown> {
  const x = LOCAL.get(key);
  if (!x) throw new Error("bold photo " + key);
  return { stock: { provider: "unsplash", id: x.id, url: x.url, author: x.author, author_url: x.author_url, source_url: x.source_url, w: x.w, h: x.h, ...(x.people ? { people: true } : {}) }, alt: T(x.alt.ar, x.alt.en) };
}

/** Small print under an offer (conditions, «السعر بيتحدد بعد الكشف»). */
export const fine = (ar: string, en: string) => p(ar, en, d({ fs: "sm", color: "muted", maxw: 640 }));

/** The honest example marker: template prices are examples until the clinic types its own. */
// Fix round: the fine print every offer carries (the price itself is the example: core hides the offer until confirmed).
export const EXAMPLE_NOTE = T("السعر يبدأ من، والنهائي بعد الكشف.", "Starting price; the final price is set after the check-up.");

/**
 * Before / after rows: per case, two labelled art plates side by side (also on phone) that the clinic replaces with
 * its own consented photos — a stock before / after would be deceptive.
 */
export function baRows(cases: [string, string][], _ar: StyleProps["ar"] = "4:5", _phoneAr?: StyleProps["ar"], _dark = false): Item[] {
  // Fix round (critique P1: no giant striped placeholders): the clinic's own consented pairs or nothing — the widget
  // renders nothing on publish without them (and the section collapses); the editor gets a hint naming the cases.
  const names = cases.map((c) => c[0].replace(/^مكان حالتك:\s*/, "")).join(" · ");
  const en = cases.map((c) => c[1].replace(/^Your case( here)?:\s*/, "")).join(" · ");
  return [row("1", [col([
    el("before_after", { variant: "pairs", pairs: [] }),
    hint(`ضع هنا صور حالاتك قبل وبعد (${names}) بموافقة مكتوبة — من غيرها القسم مش بيظهر.`, `Add your own before / after pairs here (${en}) with written consent — without them the section is not published.`),
  ], d({ gap: 4 }))])];
}

/** The consent line under every before / after block. */
export const BA_CONSENT = (): Item => p("كل الصور بموافقة مكتوبة من أصحابها، نفس الزاوية والإضاءة. النتايج بتختلف من شخص للتاني.",
  "Every photo with its owner's written consent, same angle and light. Results differ from person to person.", { ...d({ fs: "sm", color: "muted", maxw: 620 }), }) as Item;
