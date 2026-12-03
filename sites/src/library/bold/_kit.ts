// Bold kit (spec 026): the small helpers the Bold designs share — the theme's starter photos (src/library/bold/photos.json,
// merged into starter-photos.json by the integrator; until then they are resolved here), the before / after art plate
// pair, the fine-print line and the example-price note. Built only from the dsl primitives; no new node types.
import type { StyleProps } from "../../catalog.ts";
import type { Stock } from "../../stock.ts";
import type { Item } from "../dsl.ts";
import { col, d, el, eyebrow, p, photo as dslPhoto, row, T } from "../dsl.ts";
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
export const EXAMPLE_NOTE = T("* السعر مثال — اكتب سعر عيادتك قبل النشر.", "* Example price — type your clinic's price before publishing.");

/**
 * Before / after rows: per case, two labelled art plates side by side (also on phone) that the clinic replaces with
 * its own consented photos — a stock before / after would be deceptive.
 */
export function baRows(cases: [string, string][], ar: StyleProps["ar"] = "4:5", phoneAr?: StyleProps["ar"], dark = false): Item[] {
  const slot = (lab: [string, string], cap?: [string, string]) => col([
    dark ? label(lab[0], lab[1]) : eyebrow(lab[0], lab[1]),
    photo(null, { ar, plate: "stripe", ...(phoneAr ? { phoneAr } : {}) }),
    ...(cap ? [p(cap[0], cap[1], d({ fs: "sm", fw: 600 }))] : []),
  ], d({ gap: 3 }, undefined, { gap: 2 }));
  return cases.map((c) => row("1-1", [slot(["قبل", "Before"]), slot(["بعد", "After"], c)], d({ gap: 4, valign: "start" }, undefined, { gap: 3, stack: false })));
}

/** The consent line under every before / after block. */
export const BA_CONSENT = (): Item => p("ضع صور حالاتك هنا بموافقة مكتوبة من المريض — نفس الزاوية والإضاءة، من غير فلاتر. النتايج بتختلف من شخص للتاني.",
  "Put your own cases here with the patient's written consent — same angle and light, no filters. Results differ from person to person.", d({ fs: "sm", color: "muted", maxw: 620 }));
