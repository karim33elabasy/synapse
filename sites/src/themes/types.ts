// The shape of a design-language theme (spec 026, art-direction.md § 2). A theme is a bundle of tokens: fonts, type
// scale, spacing rhythm, radius, elevation, rules, colour roles (neutral surfaces, ink, one accent), how the clinic's
// brand colour is mapped in, image treatment, art plates, icon weight, motion, numerals and composition rules. The
// renderer compiles it to CSS custom properties plus the theme's own small stylesheet (`css`); the site chooses it with
// `theme.pack`. Pure data: no DOM, no Node or Worker APIs.

import type { I18n } from "../types.ts";
import type { PhWeight } from "../icons_ph.ts";

export const THEME_KEYS = ["atelier", "clinical", "warm", "bold", "noir"] as const;
export type ThemeKey = (typeof THEME_KEYS)[number];
/** The default theme of a new site and of every old site that never chose one (owner decision: Clinical). */
export const DEFAULT_THEME: ThemeKey = "clinical";

/** One step of the type scale: desktop size → phone size (px), weight, Arabic and Latin line-heights. */
export interface TypeStep {
  d: number;
  p: number;
  /** Weight; a pair is the thin / bold contrast of one display line (noir). */
  w: number | [number, number];
  lh: [number, number];
}

export type PlateKind = "arch" | "rings" | "grid" | "mono" | "grain" | "stripe" | "frame";

export interface ThemeDef {
  key: ThemeKey;
  /** Name shown to owners (Arabic first) and the one-line promise. */
  name: I18n;
  tagline: I18n;
  /** Clinics it is made for. */
  for: I18n;
  /** Font families by role (keys of FAMILIES in fonts.ts). `latin` is the Latin display face (captions, numerals). */
  fonts: { head: string; body: string; num: string; latin: string; label?: string };
  /** Body weights loaded (the text face). */
  bodyWeights: number[];
  /** Files preloaded on every page (the display face of the H1, at most two). */
  preload: string[];
  scale: { display: TypeStep; h2: TypeStep; h3: TypeStep; lead: TypeStep; body: TypeStep; small: TypeStep; label: TypeStep; num: TypeStep };
  /** Display tracking (Latin only; Arabic is never letter-spaced). */
  tracking: string;
  /** Container width (px), section rhythm (desktop / phone px). */
  container: number;
  rhythm: { tight: [number, number]; normal: [number, number]; airy: [number, number] };
  radius: { sm: string; md: string; lg: string; btn: string; arch: string };
  /** Hairline: ink alpha for `line`, rule width. */
  line: { alpha: number; width: number };
  elevation: { float: string; card: string };
  /** Surfaces and ink. `dark` themes invert roles. `hueBias` / `chroma`: tinted neutrals from the brand hue. */
  neutrals: {
    dark: boolean;
    hueBias: number;
    chroma: number;
    bg: string;
    surface: string;
    sunken: string;
    ink: string;
    ink2: string;
    muted: string;
    line: string;
    /** The dark band (footer, statement band, feature tile). */
    band: string;
    bandInk: string;
  };
  /**
   * Brand colour mapping: theme default, second colour, and how a clinic's colour is fitted to the theme (OKLCH
   * lightness / chroma window), so a clinic's colour can never produce a pastel tint or an unreadable button.
   * `button`: `brand` fills primary buttons with the brand; `ink` uses ink buttons and keeps the brand for one accent word.
   */
  brand: { default: string; accent: string; fit: { l: [number, number]; c: [number, number] }; button: "brand" | "ink" };
  image: {
    /** CSS filter for photos (the grade), for portraits, the overlay gradient for text on photos, grain opacity. */
    grade: string;
    portrait: string;
    overlay: string;
    grain: number;
    mask: "none" | "arch" | "round" | "blob";
    ratios: { hero: string; side: string; doctor: string };
  };
  /** Art plates used for empty image slots: default kind, the hero's, a doctor's without a photo. */
  plates: { default: PlateKind; hero: PlateKind; doctor: PlateKind };
  icons: PhWeight;
  motion: { rise: number; dur: number; stagger: number; heroScale: boolean };
  buttons: "pill" | "soft-rect" | "rect";
  /** Composition rules the library and the AI follow (and the design lint checks). */
  compose: {
    eyebrow: "rule" | "label" | "numbered" | "caps" | "sticker";
    header: "split" | "stacked" | "statement";
    services: string;
    doctors: string;
    hero: string;
    phoneBar: "bar" | "floating";
    notes: string;
  };
  /** Extra CSS custom properties of the theme (token overrides that are not in the common set). */
  vars?: Record<string, string>;
  /** The theme's own stylesheet: the few rules that are not tokens (eyebrow look, two-weight display, stickers…).
   * Selectors are scoped under `.th-<key>`. Logical properties only. */
  css: string;
}
