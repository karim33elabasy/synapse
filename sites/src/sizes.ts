// Responsive pictures (spec 025 T303). The editor makes 480 / 960 / 1600 px WebP copies of each picture at upload and
// stores them next to it in R2 (`<file 32 hex>-<w>.webp`); `site_publish_extras.media` tells the renderer which exist:
// `{<file>: {w, h, v: [480, 960, …]}}`. Content images get `srcset` / `sizes`, background images `image-set()` per
// breakpoint. A picture without sizes (older uploads) is used as it is.

import type { MediaSizes } from "./types.ts";

export const SIZE_WIDTHS = [480, 960, 1600] as const;

const FILE = /^\/media\/([0-9a-f]{32})\.(webp|jpg|png)$/;

/** The known sizes of a picture path, or null. */
export function sizesOf(src: string, media: MediaSizes | undefined): { w: number; h: number; v: number[]; base: string } | null {
  const m = FILE.exec(src);
  if (!m || !media) return null;
  const e = media[`${m[1]}.${m[2]}`];
  if (!e || typeof e !== "object") return null;
  const v = Array.isArray(e.v) ? e.v.filter((x) => (SIZE_WIDTHS as readonly number[]).includes(x) && x < e.w) : [];
  return { w: e.w, h: e.h, v: [...new Set(v)].sort((a, b) => a - b), base: m[1] };
}

export const variantPath = (base: string, w: number) => `/media/${base}-${w}.webp`;

/** `srcset` of a picture: its variants and itself at its own width; null without variants. */
export function srcsetOf(src: string, media: MediaSizes | undefined): string | null {
  const s = sizesOf(src, media);
  if (!s || !s.v.length) return null;
  return [...s.v.map((w) => `${variantPath(s.base, w)} ${w}w`), `${src} ${s.w}w`].join(", ");
}

/** `sizes` for a picture that takes `frac` of the content width (max 1200 px) on desktop and the full width on phones. */
export function sizesAttr(frac: number): string {
  const f = Math.max(0.1, Math.min(1, frac));
  return `(max-width:639.98px) 100vw, (max-width:1023.98px) ${f < 1 ? 50 : 100}vw, ${Math.round(1200 * f)}px`;
}

/** Background picture per breakpoint: `image-set()` of the 1x / 2x candidates, or null without variants. */
export function bgImageSet(src: string, media: MediaSizes | undefined, bp: "desktop" | "tablet" | "phone"): string | null {
  const s = sizesOf(src, media);
  if (!s || !s.v.length) return null;
  const want = bp === "phone" ? [480, 960] : bp === "tablet" ? [960, 1600] : [1600, Infinity];
  const pick = (w: number) => {
    const ok = s.v.find((x) => x >= w);
    return ok && w !== Infinity ? variantPath(s.base, ok) : src;
  };
  const one = pick(want[0]), two = pick(want[1]);
  return one === two ? `image-set(url("${one}") 1x)` : `image-set(url("${one}") 1x,url("${two}") 2x)`;
}
