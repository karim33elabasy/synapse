// Clinical · starter photos: the reviewed manifest (../starter-photos.json via ../photos.ts) plus this theme's own picks
// in ./photos.json (chosen through the Unsplash API; the integrator merges them into the manifest). `pic()` builds the
// same photo slot as dsl `photo()` for either source, with the theme's alt texts; empty (`null`) → the art plate.
import type { Item } from "../dsl.ts";
import type { Stock } from "../../stock.ts";
import { photo } from "../dsl.ts";
import { PHOTO_ALT, PHOTOS } from "../photos.ts";
import own from "./photos.json" with { type: "json" };

interface Row { id: string; author: string; author_url: string; source_url: string; url: string; w: number; h: number; people: boolean; alt: { ar: string; en: string } }
const OWN = new Map((own.photos as Row[]).map((x) => [x.id, x]));

/** The stock reference of a starter photo (for widgets that take `stock`, like the offer card). */
export function stockOf(id: string): Stock {
  if (PHOTOS[id]) return PHOTOS[id];
  const x = OWN.get(id);
  if (!x) throw new Error("starter photo " + id);
  return { provider: "unsplash", id: x.id, url: x.url, author: x.author, author_url: x.author_url, source_url: x.source_url, w: x.w, h: x.h, ...(x.people ? { people: true } : {}) };
}
/** The alt text of a starter photo. */
export const altOf = (id: string) => OWN.get(id)?.alt ?? PHOTO_ALT[id];

export function pic(id: string | null, o: Parameters<typeof photo>[1] = {}): Item {
  if (!id || PHOTOS[id]) return photo(id, o);
  const x = OWN.get(id);
  if (!x) throw new Error("starter photo " + id);
  // Same shape as dsl photo(): a stock reference, an alt text, cover fit; the style carries the frame.
  const st = stockOf(id);
  const item = photo(null, o);
  const props = { ...(item.props as Record<string, unknown>) };
  delete props.decorative;
  return { ...item, props: { stock: st, alt: o.alt ? { ar: o.alt[0], en: o.alt[1] } : x.alt, ...props } };
}
