// Icons (spec 026): Phosphor (`@phosphor-icons/core` 2.1.1, MIT) inlined as SVG per use — no icon font, only the icons
// a page uses — in one weight per theme (atelier / noir `light`, clinical `regular`, warm `duotone`, bold `bold`).
// Our own literals only (src/icons_ph.ts), never user input. The weight is set by the render entry points for the site
// being rendered (`setIconWeight`), so section renderers keep calling `icon(name)`.

import type { PhWeight } from "./icons_ph.ts";
import { PH } from "./icons_ph.ts";

let weight: PhWeight = "regular";

/** The weight of the theme being rendered (render.ts sets it before rendering a site). */
export function setIconWeight(w: PhWeight): void {
  weight = w;
}

/** Every icon key (ICON_NAMES of the catalogue are a subset). */
export const ICON_KEYS = Object.keys(PH);

/** `<svg>` for a fixed icon name (decorative: `aria-hidden`), `""` for an unknown name. */
export function icon(name: string, cls = "ic"): string {
  const set = Object.hasOwn(PH, name) ? PH[name] : null;
  if (!set) return "";
  return `<svg class="${cls}" viewBox="0 0 256 256" aria-hidden="true" focusable="false">${set[weight]}</svg>`;
}
