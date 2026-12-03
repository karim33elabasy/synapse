// Starter photos (spec 026, owner decision 2026-12-03): real photographs from the official Unsplash API, hotlinked
// from images.unsplash.com (never copied to R2, so they never count in the clinic's 100 MB), attributed to the
// photographer and Unsplash, and listed by «checks before publish» until the doctor replaces them with the clinic's own.
// A stock reference is `{provider: "unsplash", id, url, author, author_url, source_url, w?, h?, people?}`:
//   url         https://images.unsplash.com/photo-… (the API's `urls.raw`; size / crop params are added here)
//   author_url  https://unsplash.com/@user (the API's `user.links.html`)
//   source_url  https://unsplash.com/photos/<id> (the API's `links.html`)
//   people      true when the photo shows a person (the checks warn more clearly: a model must never pass for the
//               clinic's doctor or patient)

export interface Stock {
  provider: "unsplash";
  id: string;
  url: string;
  author: string;
  author_url: string;
  source_url: string;
  w?: number;
  h?: number;
  people?: boolean;
}

export const STOCK_HOST = "https://images.unsplash.com";
export const STOCK_KEYS = ["provider", "id", "url", "author", "author_url", "source_url", "w", "h", "people"] as const;
const URL_RE = /^https:\/\/images\.unsplash\.com\/(photo-[A-Za-z0-9-]{6,80}|[A-Za-z0-9_-]{6,80})(\?[A-Za-z0-9=&%._,-]{0,400})?$/;
const ID_RE = /^[A-Za-z0-9_-]{6,40}$/;
const PROFILE_RE = /^https:\/\/unsplash\.com\/@[A-Za-z0-9_.-]{1,60}$/;
const PAGE_RE = /^https:\/\/unsplash\.com\/photos\/[A-Za-z0-9_-]{6,120}$/;

/** Why a value is not a valid stock reference (`null` = valid). */
export function stockError(v: unknown): string | null {
  if (!v || typeof v !== "object" || Array.isArray(v)) return "not_object";
  const o = v as Record<string, unknown>;
  if (Object.keys(o).some((k) => !(STOCK_KEYS as readonly string[]).includes(k))) return "unknown_field";
  if (o.provider !== "unsplash") return "bad_value";
  if (typeof o.id !== "string" || !ID_RE.test(o.id)) return "bad_id";
  if (typeof o.url !== "string" || !URL_RE.test(o.url)) return "bad_link";
  if (typeof o.author !== "string" || !o.author.trim() || [...o.author].length > 80 || /[\u0000-\u001f<>]/.test(o.author)) return "bad_value";
  if (typeof o.author_url !== "string" || !PROFILE_RE.test(o.author_url)) return "bad_link";
  if (typeof o.source_url !== "string" || !PAGE_RE.test(o.source_url)) return "bad_link";
  for (const k of ["w", "h"]) if (o[k] !== undefined && (typeof o[k] !== "number" || !Number.isInteger(o[k]) || (o[k] as number) < 1 || (o[k] as number) > 20000)) return "bad_value";
  if (o.people !== undefined && typeof o.people !== "boolean") return "not_bool";
  return null;
}
export const isStock = (v: unknown): v is Stock => stockError(v) === null;

/** The photo at a width: Unsplash's imgix params (`w`, `fit=crop`, `auto=format`, quality; an optional aspect crop). */
export function stockUrl(s: Stock, w: number, ratio?: [number, number]): string {
  const base = s.url.split("?")[0];
  const h = ratio ? `&h=${Math.round((w * ratio[1]) / ratio[0])}` : "";
  return `${base}?w=${w}${h}&fit=crop&crop=entropy&auto=format&q=72`;
}

/** `srcset` of a stock photo (480 / 960 / 1600 like the clinic's own size variants). */
export function stockSrcset(s: Stock, ratio?: [number, number]): string {
  return [480, 960, 1600].map((w) => `${stockUrl(s, w, ratio)} ${w}w`).join(", ");
}

/** Every stock reference a tree (or any JSON value) holds, once each by id, in document order. */
export function stocksIn(v: unknown): Stock[] {
  const out = new Map<string, Stock>();
  const walk = (x: unknown) => {
    if (Array.isArray(x)) for (const y of x) walk(y);
    else if (x && typeof x === "object") {
      if (isStock(x)) {
        if (!out.has(x.id)) out.set(x.id, x);
        return;
      }
      for (const y of Object.values(x)) walk(y);
    }
  };
  walk(v);
  return [...out.values()];
}
