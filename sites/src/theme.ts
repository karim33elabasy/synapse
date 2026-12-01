// Fixed theme choices (FR-008): palette, font, corners and layout style, plus the
// clinic's brand colour. No custom CSS: everything resolves to tokens below.

import type { SiteData, Theme } from "./types.ts";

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
}

const HEX = /^#[0-9a-fA-F]{6}$/;

function luminance(hex: string): number {
  const c = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255).map((v) =>
    v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
  );
  return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
}

function contrast(a: string, b: string): number {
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
  return {
    palette,
    font: FONTS[t.font ?? ""] ?? FONTS.sans,
    corners: CORNERS[t.corners ?? ""] ?? CORNERS.soft,
    style,
    onPrimary: "#ffffff",
  };
}
