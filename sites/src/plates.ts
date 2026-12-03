// Art plates (spec 026 art-direction § 3.2): what an image slot shows when it has no picture — generated abstract
// compositions drawn from the theme's colour roles (arches, rings, a grid with a soft mesh, a large initial letter,
// a grainy dark mesh, a bold diagonal band with a numeral). Never a cartoon, never a person. Deterministic: the same
// seed (site + node) gives the same plate, so thumbnails and the live page agree. Inline SVG with classes only (CSP
// `style-src 'self'`: no style attributes); colours come from CSS variables (`--plate-*`) in css3.ts. < 2 KB each.

import type { PlateKind } from "./themes/index.ts";
import { escHtml } from "./escape.ts";

export const PLATE_KINDS: PlateKind[] = ["arch", "rings", "grid", "mono", "grain", "stripe"];

/** FNV-1a of a string → 0..1 values. */
function rand(seed: string): () => number {
  let h = 2166136261;
  for (let i = 0; i < seed.length; i++) h = Math.imul(h ^ seed.charCodeAt(i), 16777619);
  return () => {
    h ^= h << 13;
    h ^= h >>> 17;
    h ^= h << 5;
    return ((h >>> 0) % 10000) / 10000;
  };
}
const r1 = (n: number) => Math.round(n * 10) / 10;

function arches(rnd: () => number): string {
  const cx = 200 + (rnd() - 0.5) * 60;
  let p = "";
  for (let i = 0; i < 7; i++) {
    const r = 46 + i * 28;
    const top = 140 + (6 - i) * 6 - i * 22;
    p += `<path class="${i % 2 ? "s2" : "s1"}" d="M${r1(cx - r)} 520V${r1(top + r)}A${r} ${r} 0 0 1 ${r1(cx + r)} ${r1(top + r)}V520"/>`;
  }
  const fx = 70 + rnd() * 60;
  return `${p}<path class="f1" d="M${r1(fx)} 520V${430}A26 26 0 0 1 ${r1(fx + 52)} 430V520Z"/><path class="s2" d="M0 455H400"/>`;
}

function rings(rnd: () => number): string {
  const cx = 250 + rnd() * 100, cy = 330 + rnd() * 90;
  let p = "";
  for (let i = 1; i <= 9; i++) p += `<circle class="${i % 3 === 0 ? "s1" : "s2"}" cx="${r1(cx)}" cy="${r1(cy)}" r="${i * 44}"/>`;
  return `${p}<circle class="f1" cx="${r1(cx)}" cy="${r1(cy)}" r="12"/>`;
}

function gridArcs(rnd: () => number): string {
  const cx = 300 + rnd() * 80;
  return `<circle class="s1" cx="${r1(cx)}" cy="470" r="210"/><circle class="s2" cx="${r1(cx)}" cy="470" r="150"/>`;
}

function stripe(rnd: () => number): string {
  const y = 250 + rnd() * 80;
  return `<path class="f1" d="M-20 ${r1(y + 120)}L420 ${r1(y - 120)}V${r1(y - 40)}L-20 ${r1(y + 200)}Z"/>`;
}

function grainArcs(rnd: () => number): string {
  const cx = 80 + rnd() * 80;
  return `<circle class="s2" cx="${r1(cx)}" cy="90" r="260"/><circle class="s2" cx="${r1(cx)}" cy="90" r="330"/>`;
}

/**
 * The plate markup (decorative: `aria-hidden`). `letter`: the initial of a doctor or a service (mono / stripe plates).
 * `fit`: `slice` fills the box (photo slots), `meet` keeps the whole drawing.
 */
export function plateHtml(kind: PlateKind, seed: string, letter = "", extra = ""): string {
  const rnd = rand(seed + kind);
  const cls = `plate pl-${kind}${extra ? " " + extra : ""}`;
  if (kind === "mono") return `<span class="${cls}" aria-hidden="true"><span class="ltr-big">${escHtml([...letter][0] ?? "")}</span></span>`;
  const body = kind === "arch" ? arches(rnd) : kind === "rings" ? rings(rnd) : kind === "grid" ? gridArcs(rnd) : kind === "grain" ? grainArcs(rnd) : stripe(rnd);
  const num = kind === "stripe" && letter ? `<span class="ltr-big">${escHtml([...letter].slice(0, 4).join(""))}</span>` : "";
  return `<span class="${cls}" aria-hidden="true"><svg viewBox="0 0 400 500" preserveAspectRatio="xMidYMax slice" focusable="false">${body}</svg>${num}</span>`;
}
