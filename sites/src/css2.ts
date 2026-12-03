// Site stylesheet of builder v2 (spec 025): design tokens from the theme (colours, fonts, corners, buttons) as CSS
// variables, the self-hosted fonts in use, the v1 widget styles (widgets keep the v1 markup inside), and the v2 layer:
// sections, rows, columns, elements, the fixed extra classes and the entrance animations. Light only (explicit
// backgrounds and colours are the owner's choice; a dark theme is a later option, spec 025 Phase D).

import type { ResolvedTheme } from "./theme.ts";
import { WEB_FONTS } from "./catalog.ts";
import { minifyCss } from "./css.ts";
import { CSS3 } from "./css3.ts";
import { themeFaces, themeVars } from "./themes/index.ts";


/** `@font-face` rules of the self-hosted fonts a theme uses (Arabic and Latin subsets, `font-display: swap`). */
export function fontFaces(keys: string[]): string {
  let out = "";
  for (const k of keys) {
    const f = WEB_FONTS[k];
    if (!f) continue;
    for (const x of f.files) {
      const range = x.subset === "arabic"
        ? "U+0600-06FF,U+0750-077F,U+0870-088E,U+0890-0891,U+0898-08E1,U+08E3-08FF,U+200C-200E,U+2010-2011,U+204F,U+2E41,U+FB50-FDFF,U+FE70-FE74,U+FE76-FEFC"
        : "U+0000-00FF,U+0131,U+0152-0153,U+02BB-02BC,U+02C6,U+02DA,U+02DC,U+0304,U+0308,U+0329,U+2000-206F,U+2074,U+20AC,U+2122,U+2191,U+2193,U+2212,U+2215,U+FEFF,U+FFFD";
      out += `@font-face{font-family:"${f.family}";font-style:normal;font-weight:${x.w};font-display:swap;src:url("/_fonts/${x.file}") format("woff2");unicode-range:${range}}`;
    }
  }
  return out;
}

/**
 * `assets/site.css` (spec 026): the theme's fonts and tokens, the design-language stylesheet, the theme's own rules and
 * the site header / footer rules of the page tree. Owner font overrides (spec 025 `font` / `font_heading`, self-hosted
 * families) replace the theme's body / heading face only on a site that chose a theme (`theme.pack`).
 */
export function buildCss2(t: ResolvedTheme, chromeCss = "", explicit = false): string {
  let over = "";
  if (explicit) {
    const fam = (k: string) => (WEB_FONTS[k] ? `"${WEB_FONTS[k].family}",system-ui,sans-serif` : null);
    const body = t.webFonts[0] ? fam(t.webFonts[0]) : null;
    const head = t.webFonts[t.webFonts.length - 1] ? fam(t.webFonts[t.webFonts.length - 1]) : null;
    if (body || head) over = `:root{${body ? `--f-body:${body};` : ""}${head ? `--f-head:${head}` : ""}}`;
  }
  return minifyCss(themeFaces(t.pack) + (explicit ? fontFaces(t.webFonts) : "") + themeVars(t.pack, t.roles, t.swatches) + over + CSS3 + t.pack.css) + chromeCss;
}
