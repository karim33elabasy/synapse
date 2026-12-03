// OKLCH helpers for the design language (spec 026 § 2.5): tinted neutrals from the brand hue, the brand fitted into a
// theme's lightness / chroma window, and WCAG contrast clamps. No library (≈ 60 lines), deterministic.

const toLin = (v: number) => (v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4));
const toGam = (v: number) => (v <= 0.0031308 ? 12.92 * v : 1.055 * Math.pow(v, 1 / 2.4) - 0.055);

export function hexToRgb(hex: string): [number, number, number] {
  return [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255) as [number, number, number];
}
export function rgbToHex([r, g, b]: [number, number, number]): string {
  return "#" + [r, g, b].map((v) => Math.round(Math.min(1, Math.max(0, v)) * 255).toString(16).padStart(2, "0")).join("");
}

/** `#rrggbb` → [L 0–1, C, h degrees]. */
export function oklch(hex: string): [number, number, number] {
  const [r, g, b] = hexToRgb(hex).map(toLin);
  const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  const m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  const s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  const L = 0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s;
  const A = 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s;
  const B = 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s;
  const C = Math.sqrt(A * A + B * B);
  const h = (Math.atan2(B, A) * 180) / Math.PI;
  return [L, C, h < 0 ? h + 360 : h];
}

function fromOklch(L: number, C: number, h: number): [number, number, number] {
  const a = C * Math.cos((h * Math.PI) / 180), b = C * Math.sin((h * Math.PI) / 180);
  const l = (L + 0.3963377774 * a + 0.2158037573 * b) ** 3;
  const m = (L - 0.1055613458 * a - 0.0638541728 * b) ** 3;
  const s = (L - 0.0894841775 * a - 1.291485548 * b) ** 3;
  return [
    4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
    -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
    -0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s,
  ];
}

/** OKLCH → `#rrggbb`, reducing chroma until the colour is inside sRGB (no clipping hue shifts). */
export function hexOf(L: number, C: number, h: number): string {
  let c = C;
  for (let i = 0; i < 40; i++) {
    const rgb = fromOklch(L, c, h);
    if (rgb.every((v) => v >= -0.0005 && v <= 1.0005)) return rgbToHex(rgb.map(toGam) as [number, number, number]);
    c *= 0.92;
  }
  return rgbToHex(fromOklch(L, 0, h).map(toGam) as [number, number, number]);
}

export function luminance(hex: string): number {
  const [r, g, b] = hexToRgb(hex).map(toLin);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}
export function contrastOf(a: string, b: string): number {
  const la = luminance(a), lb = luminance(b);
  return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05);
}

/** Circular mix of two hues (degrees), `k` toward the second. */
export function mixHue(a: number, b: number, k: number): number {
  const d = ((b - a + 540) % 360) - 180;
  return (a + d * k + 360) % 360;
}

/** The same lightness as `ref` with chroma `c` on hue `h` (a tinted neutral). */
export function tint(ref: string, c: number, h: number): string {
  const [L] = oklch(ref);
  return hexOf(L, c, h);
}

/** Moves `fg` in lightness (same hue / chroma) until it reaches `min` contrast on `bg`. */
export function clampContrast(fg: string, bg: string, min: number): string {
  if (contrastOf(fg, bg) >= min) return fg;
  const [L, C, h] = oklch(fg);
  const dark = luminance(bg) > 0.4;
  for (let k = 1; k <= 60; k++) {
    const l2 = dark ? Math.max(0, L - k * 0.015) : Math.min(1, L + k * 0.015);
    const out = hexOf(l2, C, h);
    if (contrastOf(out, bg) >= min) return out;
  }
  return dark ? "#000000" : "#ffffff";
}

/** Fits a clinic colour into a theme's window: lightness and chroma clamped, hue kept. */
export function fit(hex: string, l: [number, number], c: [number, number]): string {
  const [L, C, h] = oklch(hex);
  // A near-grey brand has no usable hue: keep it neutral rather than inventing one.
  const cc = C < 0.02 ? C : Math.min(c[1], Math.max(c[0], C));
  return hexOf(Math.min(l[1], Math.max(l[0], L)), cc, h);
}
