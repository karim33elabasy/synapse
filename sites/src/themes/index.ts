// Theme engine (spec 026): the five themes, the clinic's brand colour routed through each theme's colour roles, and
// the compilation of a theme to CSS custom properties (`:root{…}`) + `@font-face` rules + the theme's own stylesheet.
// Switching the theme restyles every page without touching content: pages only ever name roles (tokens, classes,
// style keys), never a theme's values.

import type { ThemeDef, ThemeKey, TypeStep } from "./types.ts";
import { DEFAULT_THEME, THEME_KEYS } from "./types.ts";
import { atelier } from "./atelier.ts";
import { clinical } from "./clinical.ts";
import { warm } from "./warm.ts";
import { bold } from "./bold.ts";
import { noir } from "./noir.ts";
import { clampContrast, contrastOf, fit, hexOf, mixHue, oklch, tint } from "./color.ts";
import { faceCss, filesOf, stack } from "./fonts.ts";

export type { PlateKind, ThemeDef, ThemeKey } from "./types.ts";
export { DEFAULT_THEME, THEME_KEYS } from "./types.ts";

export const THEMES: Record<ThemeKey, ThemeDef> = { atelier, clinical, warm, bold, noir };

/** Old `theme.style` values (spec 024/025 templates) → the theme that replaces them. */
export const STYLE_TO_THEME: Record<string, ThemeKey> = { classic: "clinical", bold: "bold", landing: "bold" };
/** Old library style families (spec 025 refresh) → the theme whose designs replace them. */
export const FAMILY_TO_THEME: Record<string, ThemeKey> = { clean: "clinical", bold: "bold", soft: "warm" };

export function themeKeyOf(theme: { pack?: unknown; style?: unknown } | undefined | null): ThemeKey {
  const p = theme?.pack;
  if (typeof p === "string" && (THEME_KEYS as readonly string[]).includes(p)) return p as ThemeKey;
  const s = theme?.style;
  if (typeof s === "string" && STYLE_TO_THEME[s]) return STYLE_TO_THEME[s];
  return DEFAULT_THEME;
}

/** The colour roles of a theme for a brand colour (null = the theme's own). All `#rrggbb` or 8-digit hex. */
export interface Roles {
  [k: string]: string;
}

const mix = (a: string, b: string, k: number): string => {
  const ch = (h: string, i: number) => parseInt(h.slice(i, i + 2), 16);
  return "#" + [1, 3, 5].map((i) => Math.round(ch(a, i) * k + ch(b, i) * (1 - k)).toString(16).padStart(2, "0")).join("");
};
const alpha = (hex: string, a: number) => hex + Math.round(a * 255).toString(16).padStart(2, "0");

export function rolesOf(def: ThemeDef, brandIn: string | null, accentIn: string | null): Roles {
  const n = def.neutrals;
  const own = !brandIn || brandIn.toLowerCase() === def.brand.default;
  const brand = own ? def.brand.default : fit(brandIn!, def.brand.fit.l, def.brand.fit.c);
  // Tinted neutrals: the brand hue (biased toward the theme's warm / cool side) at a whisper of chroma.
  const [, bc, bh] = oklch(brand);
  const hue = mixHue(bh, n.hueBias, bc < 0.02 ? 1 : 0.55);
  const tn = (ref: string, c = n.chroma) => (own ? ref : tint(ref, c, hue));
  const bg = tn(n.bg), surface = n.surface === "#ffffff" ? "#ffffff" : tn(n.surface), sunken = tn(n.sunken), line = def.line.alpha >= 1 ? n.line : tn(n.line);
  // P1-28: text tokens hold AA (4.5:1, with a rounding margin) on every light surface a section can sit on, not only
  // the page background (eyebrows and links on the sunken bands failed at 4.2–4.4).
  const onAll = (fg: string) => [bg, sunken, surface].reduce((c, b) => clampContrast(c, b, 4.6), fg);
  const ink = n.ink, ink2 = tn(n.ink2, 0.012), muted = onAll(tn(n.muted, 0.012));
  const band = own || n.dark ? n.band : tint(n.band, Math.min(0.03, n.chroma * 2.5), hue);
  const accent = accentIn && !own ? fit(accentIn, [0.45, 0.8], [0.04, 0.2]) : def.key === "noir" ? brand : def.brand.accent;
  const brandText = onAll(brand);
  const brandOnDark = clampContrast(n.dark ? brand : hexOf(Math.max(0.78, oklch(brand)[0]), Math.min(0.12, bc), bh), band, 4.5);
  const onBrand = contrastOf("#ffffff", brand) >= contrastOf(n.dark ? n.bg : ink, brand) ? "#ffffff" : (n.dark ? n.bg : ink);
  const brandFillOk = contrastOf(onBrand, brand) >= 4.5;
  const useBrandBtn = def.brand.button === "brand" && brandFillOk;
  const btnBg = useBrandBtn ? brand : ink;
  const btnInk = useBrandBtn ? onBrand : bg;
  const [bl, bcc, bhh] = oklch(btnBg);
  const btnHover = hexOf(n.dark ? Math.min(1, bl + 0.05) : bl > 0.5 ? bl - 0.06 : bl + (useBrandBtn ? -0.06 : 0.12), bcc, bhh);
  const onAccent = contrastOf("#ffffff", accent) >= contrastOf("#0d0d0d", accent) ? "#ffffff" : "#0d0d0d";
  const bandInk = n.bandInk;
  const dark = n.dark;
  return {
    bg, surface, sunken, ink, "ink-2": ink2, muted, line, "line-2": def.line.alpha >= 1 ? ink : mix(ink, bg, dark ? 0.24 : 0.2),
    band, "band-ink": bandInk, "band-ink-2": mix(bandInk, band, 0.78), "band-muted": clampContrast(mix(bandInk, band, 0.62), band, 4.6),
    "band-line": mix(bandInk, band, 0.14), "band-line-2": mix(bandInk, band, 0.3), "band-surface": mix(bandInk, band, 0.07),
    brand, "brand-ink": onBrand, "brand-soft": mix(brand, bg, dark ? 0.16 : 0.09), "brand-text": brandText, "brand-on-dark": brandOnDark,
    accent, "accent-ink": onAccent, "accent-text": onAll(accent),
    wa: "#1fa855", "wa-ic": dark ? "#3ccf7a" : "#1f9d55", "wa-text": clampContrast("#1f9d55", surface, 4.5),
    ok: dark ? "#5ccf8f" : "#13804b", "ok-soft": dark ? "#5ccf8f26" : "#13804b24", err: dark ? "#ff8a80" : "#b42318",
    "price-old": muted,
    // Fix round 3 (CRITIQUE3 P2-18): the star holds 3:1 on the page and on cards (the gold darkens just enough).
    star: dark ? brand : clampContrast(clampContrast(def.key === "atelier" ? def.brand.accent : "#e8a317", bg, 3.1), surface, 3.1),
    focus: dark ? brand : brandText,
    "btn-bg": btnBg, "btn-ink": btnInk, "btn-bg-h": btnHover,
    "btn-bg-dark": dark ? btnBg : bandInk, "btn-ink-dark": dark ? btnInk : band,
    "field-bg": dark ? n.sunken : surface,
    "hd-bg": alpha(bg, 0.92), "dock-bg": alpha(bg, 0.94), glass: alpha(surface, 0.92),
    "ft-bg": band, "ft-ink": bandInk, "ft-ink-2": clampContrast(mix(bandInk, band, 0.74), band, 4.6), "ft-muted": clampContrast(mix(bandInk, band, 0.6), band, 4.6), "ft-line": mix(bandInk, band, 0.14),
    "plate-bg": dark ? "#1a1816" : def.key === "clinical" ? mix(brand, "#ffffff", 0.1) : sunken,
    "plate-ink": mix(brand, dark ? "#1a1816" : sunken, 0.38), "plate-ink-2": mix(brand, dark ? "#1a1816" : sunken, 0.18),
    "plate-fill": mix(brand, dark ? "#1a1816" : sunken, 0.75), "plate-letter": dark ? brand : brandText,
    "plate-hatch": alpha(ink, dark ? 0.05 : 0.045), "plate-grid": alpha(brand, 0.09), "plate-mesh": alpha(brand, dark ? 0.3 : 0.32),
    "plate-mesh-2": alpha(dark ? brand : accent, 0.2),
  };
}

const fluid = (p: number, d: number) => {
  if (p === d) return `${d}px`;
  const v = ((d - p) / (1440 - 390)) * 100;
  const b = p - v * 3.9;
  return `clamp(${p}px,${+b.toFixed(2)}px + ${+v.toFixed(3)}vw,${d}px)`;
};
const w1 = (s: TypeStep) => (Array.isArray(s.w) ? s.w[0] : s.w);
const w2 = (s: TypeStep) => (Array.isArray(s.w) ? s.w[1] : Math.min(900, w1(s) + 100));

const GRAIN = `url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='160' height='160'%3E%3Cfilter id='n'%3E%3CfeTurbulence type='fractalNoise' baseFrequency='.9' numOctaves='3' stitchTiles='stitch'/%3E%3C/filter%3E%3Crect width='160' height='160' filter='url(%23n)' opacity='.9'/%3E%3C/svg%3E")`;
const SQUIGGLE = `url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 200 20' preserveAspectRatio='none'%3E%3Cpath d='M2 14C30 6 58 5 88 9s62 8 108-3' fill='none' stroke='%23000' stroke-width='6' stroke-linecap='round'/%3E%3C/svg%3E")`;

/** The theme's tokens as CSS custom properties (one `:root` rule). */
export function themeVars(def: ThemeDef, roles: Roles, swatches: { name: string; hex: string }[] = []): string {
  const s = def.scale;
  const btnH = def.buttons === "soft-rect" ? 46 : 50;
  const field = { atelier: "12px", clinical: "12px", warm: "16px", bold: "8px", noir: "14px" }[def.key];
  const dock = { atelier: "14px", clinical: "12px", warm: "18px", bold: "8px", noir: "999px" }[def.key];
  const v: Record<string, string> = {
    "--scheme": def.neutrals.dark ? "dark" : "light",
    "--f-head": stack(def.fonts.head, def.fonts.latin !== def.fonts.head ? def.fonts.latin : undefined),
    "--f-body": stack(def.fonts.body),
    "--f-num": stack(def.fonts.num, def.fonts.num !== def.fonts.body ? def.fonts.body : undefined),
    "--f-latin": stack(def.fonts.latin),
    "--f-label": stack(def.fonts.label ?? def.fonts.body),
    "--fs-display": fluid(s.display.p, s.display.d), "--fs-h2": fluid(s.h2.p, s.h2.d), "--fs-h3": fluid(s.h3.p, s.h3.d),
    "--fs-lead": fluid(s.lead.p, s.lead.d), "--fs-body": fluid(s.body.p, s.body.d), "--fs-small": fluid(s.small.p, s.small.d),
    "--fs-label": fluid(s.label.p, s.label.d), "--fs-num": fluid(s.num.p, s.num.d), "--fs-price": "19px", "--fs-offer": fluid(44, 88),
    "--fs-quote": def.key === "noir" ? fluid(24, 38) : fluid(22, 32), "--fs-btn": "16px",
    "--fw-display": String(w1(s.display)), "--fw-strong": String(w2(s.display)), "--fw-h2": String(w1(s.h2)), "--fw-h3": String(w1(s.h3)),
    "--fw-label": String(w1(s.label)), "--fw-num": String(w1(s.num)), "--fw-price": String(Math.min(600, w1(s.num) + 100)),
    "--fw-quote": def.key === "noir" ? "300" : String(Math.max(400, w1(s.h3) - 100)),
    "--lh-display": String(s.display.lh[0]), "--lh-display-la": String(s.display.lh[1]), "--lh-h2": String(s.h2.lh[0]), "--lh-h2-la": String(s.h2.lh[1]),
    "--lh-body": String(s.body.lh[0]), "--lh-body-la": String(s.body.lh[1]), "--lh-lead": String(s.lead.lh[0]),
    "--ls-display": def.tracking,
    "--container": `${def.container}px`, "--maxw": `${def.container}px`, "--gut": "clamp(16px,4vw,64px)",
    "--pad-tight": fluid(def.rhythm.tight[1], def.rhythm.tight[0]), "--pad-normal": fluid(def.rhythm.normal[1], def.rhythm.normal[0]),
    "--pad-airy": fluid(def.rhythm.airy[1], def.rhythm.airy[0]),
    "--r-sm": def.radius.sm, "--r-md": def.radius.md, "--r-lg": def.radius.lg, "--r-btn": def.radius.btn, "--r-arch": def.radius.arch,
    "--r-field": field, "--r-dock": dock,
    "--el-float": def.elevation.float, "--el-card": def.elevation.card,
    "--btn-h": `${btnH}px`, "--hd-h": "76px",
    "--grade": def.image.grade, "--portrait": def.image.portrait, "--overlay": def.image.overlay, "--grain": String(def.image.grain),
    "--grain-img": GRAIN, "--squiggle": SQUIGGLE,
    "--ease": "cubic-bezier(.2,.7,.2,1)", "--dur": "200ms", "--dur-in": `${def.motion.dur}ms`, "--rise": `${def.motion.rise}px`,
    "--ghost": "rgb(0 0 0/.06)", "--glow": "none", "--feat-line": "var(--line-2)", "--rule-strong": "var(--line)",
  };
  for (const [k, x] of Object.entries(roles)) v[`--${k}`] = x;
  // The owner's named swatches (spec 025) stay available to nodes as `sw-<name>`.
  for (const x of swatches) v[`--sw-${x.name}`] = x.hex;
  Object.assign(v, def.vars ?? {});
  // Spec 025 names kept for old trees and widgets: --p, --a, --fg, --card, --soft and the page's own copies (--*0).
  Object.assign(v, {
    "--p": "var(--brand)", "--a": "var(--accent)", "--onp": "var(--brand-ink)", "--ona": "var(--accent-ink)", "--fg": "var(--ink)",
    "--card": "var(--surface)", "--soft": "var(--sunken)", "--brand2": "var(--accent)",
    "--fg0": roles.ink, "--bg0": roles.bg, "--card0": roles.surface, "--soft0": roles.sunken, "--line0": roles.line, "--muted0": roles.muted,
  });
  return `:root{${Object.entries(v).map(([k, x]) => `${k}:${x}`).join(";")}}`;
}

/** Font families (and body weights) a theme's pages load. */
export function fontPlan(def: ThemeDef): { key: string; weights?: number[] }[] {
  const out: { key: string; weights?: number[] }[] = [];
  const add = (key: string, weights?: number[]) => {
    if (!out.some((x) => x.key === key)) out.push({ key, weights });
  };
  add(def.fonts.head);
  add(def.fonts.body, def.bodyWeights);
  add(def.fonts.num);
  add(def.fonts.latin);
  if (def.fonts.label) add(def.fonts.label, def.bodyWeights);
  return out;
}

/** Bytes of every font file a theme declares (the budget test: ≤ 150 KB per page). */
export function fontBytes(def: ThemeDef): number {
  return filesOf(fontPlan(def)).reduce((a, f) => a + f.bytes, 0);
}

/** `@font-face` rules of a theme. */
export function themeFaces(def: ThemeDef): string {
  return faceCss(fontPlan(def));
}
