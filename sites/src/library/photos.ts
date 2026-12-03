// Starter photos of the library (spec 026): the reviewed Unsplash photos of starter-photos.json as stock references
// (src/stock.ts), with Arabic / English alt texts. Hotlinked and credited on the page; the doctor replaces them.

import type { I18n } from "../types.ts";
import type { Stock } from "../stock.ts";
import manifest from "./starter-photos.json" with { type: "json" };

interface Row { id: string; author: string; author_url: string; source_url: string; url: string; w: number; h: number; people: boolean; alt?: I18n }

export const PHOTOS: Record<string, Stock> = Object.fromEntries((manifest.photos as Row[]).map((x) => [x.id, {
  provider: "unsplash", id: x.id, url: x.url, author: x.author, author_url: x.author_url, source_url: x.source_url, w: x.w, h: x.h,
  ...(x.people ? { people: true } : {}),
} as Stock]));

/** Alt texts: the manifest's own `alt` (theme picks), else the reference set below. */
export const PHOTO_ALT: Record<string, I18n> = {
  ...Object.fromEntries((manifest.photos as Row[]).filter((x) => x.alt).map((x) => [x.id, x.alt!])),
  XJptUS8nbhs: { ar: "كرسي أسنان برتقالي في غرفة كشف مضيئة", en: "An orange dental chair in a bright treatment room" },
  Fdku_oMrDvk: { ar: "غرفة كشف أسنان هادية بإضاءة طبيعية", en: "A calm dental treatment room in daylight" },
  VBzRklOb7JA: { ar: "صالة انتظار بكراسي بيضا ونباتات", en: "A waiting room with white chairs and plants" },
  "2d3cHa8RMSY": { ar: "كراسي انتظار حمرا جنب شباك", en: "Red waiting chairs by a window" },
  "44jaETSVX2I": { ar: "كرسي أسنان أبيض جنب شباك", en: "A white dental chair by a window" },
  QWgq6Rjw0SE: { ar: "أشعة بانوراما للأسنان والفك", en: "A panoramic dental X-ray" },
  MCSmR0mw1CU: { ar: "غرفة علاج بكرسي وإضاءة هادية", en: "A treatment room with a chair and soft lights" },
};
