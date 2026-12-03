// Fixed theme choices (FR-008): palette, font, corners and layout style, plus the
// clinic's brand colour. No custom CSS: everything resolves to tokens below.

import type { SiteData, Theme } from "./types.ts";
import { HEX, WEB_FONTS } from "./catalog.ts";
import type { Roles, ThemeDef, ThemeKey } from "./themes/index.ts";
import { rolesOf, themeKeyOf, THEMES } from "./themes/index.ts";

export interface Palette {
  /** Main colour (buttons, links). */
  primary: string;
  /** Second colour (chips, accents). */
  accent: string;
  /** Light page tint. */
  tint: string;
  /** Dark-mode main colour (lighter, for contrast on dark). */
  primaryDark: string;
  accentDark: string;
}

export const PALETTES: Record<string, Palette> = {
  teal: { primary: "#0f766e", accent: "#0369a1", tint: "#f0fdfa", primaryDark: "#2dd4bf", accentDark: "#7dd3fc" },
  blue: { primary: "#1d4ed8", accent: "#0891b2", tint: "#eff6ff", primaryDark: "#93c5fd", accentDark: "#67e8f9" },
  coral: { primary: "#c2410c", accent: "#be123c", tint: "#fff7ed", primaryDark: "#fdba74", accentDark: "#fda4af" },
  green: { primary: "#15803d", accent: "#4d7c0f", tint: "#f0fdf4", primaryDark: "#86efac", accentDark: "#bef264" },
  plum: { primary: "#7e22ce", accent: "#be185d", tint: "#faf5ff", primaryDark: "#d8b4fe", accentDark: "#f9a8d4" },
  slate: { primary: "#334155", accent: "#0f766e", tint: "#f8fafc", primaryDark: "#cbd5e1", accentDark: "#5eead4" },
};

/** System font stacks only (no web font download). Arabic faces first for Arabic pages. */
export const FONTS: Record<string, { latin: string; arabic: string; heading: string; headingArabic: string }> = {
  sans: {
    latin: 'system-ui, -apple-system, "Segoe UI", Roboto, "Helvetica Neue", Arial, "Noto Sans", sans-serif',
    arabic: 'system-ui, -apple-system, "Segoe UI", Tahoma, "Noto Sans Arabic", "Geeza Pro", "Arial", sans-serif',
    heading: 'system-ui, -apple-system, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif',
    headingArabic: 'system-ui, -apple-system, "Segoe UI", Tahoma, "Noto Sans Arabic", "Geeza Pro", sans-serif',
  },
  serif: {
    latin: 'system-ui, -apple-system, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif',
    arabic: 'system-ui, -apple-system, "Segoe UI", Tahoma, "Noto Sans Arabic", "Geeza Pro", sans-serif',
    heading: 'Georgia, "Iowan Old Style", "Palatino Linotype", "Times New Roman", serif',
    headingArabic: '"Noto Naskh Arabic", "Traditional Arabic", "Times New Roman", "Geeza Pro", serif',
  },
  rounded: {
    latin: 'ui-rounded, "SF Pro Rounded", system-ui, -apple-system, "Segoe UI", Roboto, Arial, sans-serif',
    arabic: 'system-ui, -apple-system, "Segoe UI", Tahoma, "Noto Sans Arabic", "Geeza Pro", sans-serif',
    heading: 'ui-rounded, "SF Pro Rounded", system-ui, -apple-system, "Segoe UI", Roboto, Arial, sans-serif',
    headingArabic: 'system-ui, -apple-system, "Segoe UI", Tahoma, "Noto Sans Arabic", "Geeza Pro", sans-serif',
  },
};

/** Corner radius scale: [small, card, button]. */
export const CORNERS: Record<string, [string, string, string]> = {
  square: ["2px", "4px", "4px"],
  soft: ["6px", "12px", "10px"],
  round: ["10px", "20px", "999px"],
};

export const STYLES = ["classic", "bold", "landing"] as const;

export interface ResolvedTheme {
  palette: Palette;
  font: (typeof FONTS)[string];
  corners: [string, string, string];
  style: string;
  /** Text colour on the primary colour (light mode; dark mode uses dark text on the light primary). */
  onPrimary: string;
  /** v2 design tokens (spec 025): page colours (owner's overrides or the defaults) and button style. */
  colors: { text: string; bg: string; surface: string; soft: string; muted: string | null; success: string; danger: string };
  /** Named brand swatches (`--sw-<name>`). */
  swatches: { name: string; hex: string }[];
  /** Readable text on the accent colour. */
  onAccent: string;
  buttons: "solid" | "soft" | "outline";
  /** Self-hosted font families in use (`@font-face` from `/_fonts/`), body and heading keys. */
  webFonts: string[];
  /** Spec 026: the design-language theme of the site (`theme.pack`, old `style` mapped), its colour roles for the
   * clinic's brand colour, and the numerals of the site (`latn` 300 by default, `arab` ٣٠٠). */
  key: ThemeKey;
  pack: ThemeDef;
  roles: Roles;
  numerals: "latn" | "arab";
}

export const NUMERALS = ["latn", "arab"] as const;


function luminance(hex: string): number {
  const c = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255).map((v) =>
    v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
  );
  return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
}

export function contrast(a: string, b: string): number {
  const la = luminance(a), lb = luminance(b);
  return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05);
}

/** Theme choices + brand colour → tokens. Unknown choices fall back to the defaults. */
export function resolveTheme(theme: Theme | undefined, data: SiteData): ResolvedTheme {
  const t = theme ?? {};
  const base = PALETTES[t.palette ?? ""] ?? PALETTES.teal;
  const palette = { ...base };
  const brand = data.clinic.brand?.primary;
  // A brand colour is used only when white text stays readable on it (WCAG AA for large text).
  if (typeof brand === "string" && HEX.test(brand) && contrast(brand, "#ffffff") >= 3) {
    palette.primary = brand.toLowerCase();
  }
  const accent = data.clinic.brand?.accent;
  if (typeof accent === "string" && HEX.test(accent) && contrast(accent, "#ffffff") >= 3) {
    palette.accent = accent.toLowerCase();
  }
  const style = (STYLES as readonly string[]).includes(t.style ?? "") ? t.style! : "classic";
  // v2 tokens: the owner's colours win over the palette (still only #rrggbb, checked by validateSite).
  const c = (t as { colors?: Record<string, unknown> }).colors ?? {};
  const hex = (v: unknown, d: string) => (typeof v === "string" && HEX.test(v) ? v.toLowerCase() : d);
  if (typeof c.primary === "string" && HEX.test(c.primary)) palette.primary = c.primary.toLowerCase();
  if (typeof c.accent === "string" && HEX.test(c.accent)) palette.accent = c.accent.toLowerCase();
  const colors = {
    text: hex(c.text, "#0f172a"), bg: hex(c.bg, "#ffffff"), surface: hex(c.surface, "#ffffff"), soft: hex(c.soft, palette.tint),
    muted: typeof c.muted === "string" && HEX.test(c.muted) ? c.muted.toLowerCase() : null,
    success: hex(c.success, "#15803d"), danger: hex(c.danger, "#b91c1c"),
  };
  const sw = (t as { swatches?: unknown }).swatches;
  const swatches = (Array.isArray(sw) ? sw : []).filter((x): x is { name: string; hex: string } =>
    !!x && typeof x === "object" && /^[a-z0-9]{1,12}$/.test(String((x as { name?: unknown }).name)) && HEX.test(String((x as { hex?: unknown }).hex))).slice(0, 6)
    .map((x) => ({ name: x.name, hex: x.hex.toLowerCase() }));
  const fontKey = t.font ?? "";
  const headKey = (t as { font_heading?: string }).font_heading ?? fontKey;
  const webFonts = [...new Set([fontKey, headKey].filter((k) => Object.hasOwn(WEB_FONTS, k)))];
  const baseFont = FONTS[fontKey] ?? FONTS.sans;
  const font = { ...baseFont };
  if (Object.hasOwn(WEB_FONTS, fontKey)) {
    const fam = `"${WEB_FONTS[fontKey].family}", `;
    font.latin = fam + FONTS.sans.latin;
    font.arabic = fam + FONTS.sans.arabic;
  }
  font.heading = font.latin;
  font.headingArabic = font.arabic;
  if (FONTS[headKey]) {
    font.heading = FONTS[headKey].heading;
    font.headingArabic = FONTS[headKey].headingArabic;
  } else if (Object.hasOwn(WEB_FONTS, headKey)) {
    const fam = `"${WEB_FONTS[headKey].family}", `;
    font.heading = fam + FONTS.sans.heading;
    font.headingArabic = fam + FONTS.sans.headingArabic;
  }
  if (FONTS[fontKey] && headKey === fontKey) {
    font.heading = baseFont.heading;
    font.headingArabic = baseFont.headingArabic;
  }
  const btn = (t as { buttons?: string }).buttons;
  // Spec 026: the theme. The brand comes from the owner's colour, else the clinic's, else (an old site that never chose
  // a theme) its old palette preset, else the theme's own; it is fitted into the theme's roles (never a pastel tint).
  const key = themeKeyOf(t as { pack?: unknown; style?: unknown });
  const pack = THEMES[key];
  const legacy = typeof (t as { pack?: unknown }).pack !== "string";
  const ownBrand = typeof c.primary === "string" && HEX.test(c.primary) ? c.primary.toLowerCase()
    : typeof brand === "string" && HEX.test(brand) ? brand.toLowerCase()
    : legacy && PALETTES[t.palette ?? ""] ? PALETTES[t.palette!].primary : null;
  const ownAccent = typeof c.accent === "string" && HEX.test(c.accent) ? c.accent.toLowerCase()
    : typeof accent === "string" && HEX.test(accent) ? accent.toLowerCase() : null;
  const roles = rolesOf(pack, ownBrand, ownAccent);
  palette.primary = roles.brand;
  palette.accent = roles.accent;
  const numerals = (t as { numerals?: unknown }).numerals === "arab" ? "arab" : "latn";
  return {
    key, pack, roles, numerals,
    palette,
    font,
    corners: CORNERS[t.corners ?? ""] ?? CORNERS.soft,
    style,
    onPrimary: readableOn(palette.primary),
    onAccent: readableOn(palette.accent),
    colors,
    swatches,
    buttons: btn === "soft" || btn === "outline" ? btn : "solid",
    webFonts,
  };
}

/** White or near-black, whichever reads better on `bg` (WCAG contrast). */
export function readableOn(bg: string): string {
  return contrast(bg, "#ffffff") >= contrast(bg, "#0f172a") ? "#ffffff" : "#0f172a";
}

function mix(a: string, b: string, k: number): string {
  const ch = (h: string, i: number) => parseInt(h.slice(i, i + 2), 16);
  return "#" + [1, 3, 5].map((i) => Math.round(ch(a, i) * (1 - k) + ch(b, i) * k).toString(16).padStart(2, "0")).join("");
}

/** A tonal scale of a base colour (50 … 900), hover / pressed states and a light variant for dark backgrounds. */
export function tonalScale(base: string): Record<string, string> {
  const out: Record<string, string> = {};
  const steps: [string, string, number][] = [["50", "#ffffff", 0.92], ["100", "#ffffff", 0.84], ["200", "#ffffff", 0.68], ["300", "#ffffff", 0.5],
    ["400", "#ffffff", 0.25], ["500", "#ffffff", 0], ["600", "#000000", 0.12], ["700", "#000000", 0.28], ["800", "#000000", 0.44], ["900", "#000000", 0.6]];
  for (const [k, to, f] of steps) out[k] = mix(base.toLowerCase(), to, f);
  out.hover = mix(base, "#000000", 0.1);
  out.pressed = mix(base, "#000000", 0.2);
  out.dark = mix(base, "#ffffff", 0.45);
  return out;
}

export interface ContrastCheck {
  pair: string;
  fg: string;
  bg: string;
  ratio: number;
  ok: boolean;
  /** A nearby colour that passes (same hue, darker or lighter), when it does not. */
  fix?: string;
}

/**
 * The editor's palette check (spec 025): text on page background, muted text, buttons, accent; WCAG AA 4.5 for body
 * text, 3 for large text / buttons. Each failure comes with an automatic fix suggestion.
 */
export function paletteReport(colors: Record<string, string>): ContrastCheck[] {
  const c = { primary: "#0f766e", accent: "#0369a1", text: "#0f172a", bg: "#ffffff", surface: "#ffffff", ...colors };
  const pairs: [string, string, string, number][] = [
    ["text/bg", c.text, c.bg, 4.5], ["text/surface", c.text, c.surface, 4.5], ["primary/bg (links)", c.primary, c.bg, 4.5],
    ["on-primary/primary (buttons)", readableOn(c.primary), c.primary, 3], ["on-accent/accent", readableOn(c.accent), c.accent, 3],
  ];
  if (colors.muted) pairs.push(["muted/bg", colors.muted, c.bg, 4.5]);
  return pairs.filter(([, a, b]) => HEX.test(a) && HEX.test(b)).map(([pair, fg, bg, min]) => {
    const ratio = Math.round(contrast(fg, bg) * 100) / 100;
    const out: ContrastCheck = { pair, fg, bg, ratio, ok: ratio >= min };
    if (!out.ok) {
      const towards = luminance(bg) > 0.5 ? "#000000" : "#ffffff";
      for (let k = 0.05; k <= 1; k += 0.05) {
        const f = mix(fg, towards, k);
        if (contrast(f, bg) >= min) {
          out.fix = f;
          break;
        }
      }
    }
    return out;
  });
}
