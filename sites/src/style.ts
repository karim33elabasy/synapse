// Style compiler of builder v2 (spec 025): the typed style object of every node → CSS rules in the page's own
// stylesheet (`assets/pg*.css`), one class per styled node (`.i-<id>`), desktop first with tablet / phone overrides in
// media queries. No inline style attribute is ever written (CSP `style-src 'self'`). Every value comes from a checked
// enum, an integer range, a colour token or `#rrggbb`, or a media path matching MEDIA_PATH, so nothing the owner typed
// can break out of a declaration.

import type { Background, Bp, Node, Style, StyleProps } from "./catalog.ts";
import { BP_MEDIA, HEX, LAYOUTS, SPACE } from "./catalog.ts";
import { isImagePath, MEDIA_PATH } from "./schema.ts";
import type { MediaSizes } from "./types.ts";
import { bgImageSet } from "./sizes.ts";
import { isStock, stockUrl } from "./stock.ts";
import { sampleOf } from "./samples.ts";

// Colour tokens → the theme's colour roles (spec 026): text in the brand colour uses its readable variant.
const COLOR_VAR: Record<string, string> = {
  primary: "var(--brand-text)", accent: "var(--accent-text)", text: "var(--ink)", muted: "var(--muted)", bg: "var(--bg)", surface: "var(--surface)",
  soft: "var(--sunken)", line: "var(--line)", "on-primary": "var(--brand-ink)", success: "var(--ok)", danger: "var(--err)", white: "#fff", black: "#000",
};
// Font sizes are steps of the theme's type scale (spec 026), so a heading set to `5xl` is the theme's display size.
export const FS: Record<string, string> = {
  xs: "calc(var(--fs-small) * .9)", sm: "var(--fs-small)", md: "var(--fs-body)", lg: "var(--fs-lead)", xl: "calc(var(--fs-h3) * 1.08)",
  "2xl": "calc(var(--fs-h3) * 1.35)", "3xl": "var(--fs-h2)", "4xl": "calc(var(--fs-display) * .82)", "5xl": "var(--fs-display)",
};
const LH: Record<string, string> = { tight: "1.2", normal: "1.6", loose: "1.95" };
const RADIUS: Record<string, string> = { none: "0", sm: "var(--r-sm)", md: "var(--r-md)", lg: "var(--r-lg)", xl: "var(--r-lg)", full: "999px" };
const SHADOW: Record<string, string> = {
  none: "none", sm: "0 1px 3px rgba(15,23,42,.08),0 1px 2px rgba(15,23,42,.06)", md: "0 10px 24px -12px rgba(15,23,42,.25)",
  lg: "0 22px 44px -20px rgba(15,23,42,.35)", xl: "0 34px 70px -28px rgba(15,23,42,.45)",
};
const ALIGN_FLEX: Record<string, string> = { start: "flex-start", center: "center", end: "flex-end", stretch: "stretch" };

/** Backgrounds name the theme's own colours (not the ones a dark section swapped for its text). */
const BG_VAR: Record<string, string> = { surface: "var(--card0)", bg: "var(--bg0)", soft: "var(--soft0)", line: "var(--line0)", text: "var(--fg0)", muted: "var(--muted0)", primary: "var(--brand)", accent: "var(--accent)" };
const FF: Record<string, string> = { head: "var(--f-head)", body: "var(--f-body)", num: "var(--f-num)" };
const LS: Record<string, string> = { tight: "-.02em", normal: "0", wide: ".08em" };
const MASK: Record<string, string> = { none: "0", arch: "var(--r-arch)", round: "var(--r-lg)", blob: "58% 42% 46% 54%/48% 56% 44% 52%" };
const TREAT: Record<string, string> = { none: "none", natural: "var(--grade)", mono: "grayscale(1) contrast(1.06)", duotone: "grayscale(1) contrast(1.12)", cinematic: "var(--grade)" };
const PAD: Record<string, string> = { tight: "var(--pad-tight)", normal: "var(--pad-normal)", airy: "var(--pad-airy)", bleed: "0" };

export function colorCss(v: unknown, bg = false): string | null {
  if (typeof v !== "string") return null;
  if (bg && BG_VAR[v]) return BG_VAR[v];
  if (COLOR_VAR[v]) return COLOR_VAR[v];
  if (/^sw-[a-z0-9]{1,12}$/.test(v)) return `var(--${v},var(--p))`;
  return HEX.test(v) ? v.toLowerCase() : null;
}

const px = (n: number) => `${n}px`;
const step = (v: unknown) => (typeof v === "number" && Number.isInteger(v) && v >= 0 && v < SPACE.length ? px(SPACE[v]) : null);
const int = (v: unknown, min: number, max: number) => (typeof v === "number" && Number.isInteger(v) && v >= min && v <= max ? v : null);

interface Out {
  /** Declarations on the node itself. */
  self: string[];
  /** Extra rules: [selector suffix, declarations]. */
  more: [string, string[]][];
}

const LIGHT_TOKENS = ["surface", "bg", "white", "soft"];
const DARK_TOKENS = ["primary", "accent", "black", "text"];
function lum(hex: string): number {
  const c = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255).map((v) => (v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)));
  return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
}
/** Text that stays readable on a background colour (a light card inside a dark section, a dark band in a light page). */
function inkFor(v: unknown): "light" | "dark" | null {
  if (typeof v !== "string") return null;
  if (LIGHT_TOKENS.includes(v)) return "dark";
  if (DARK_TOKENS.includes(v)) return "light";
  if (HEX.test(v)) return lum(v) > 0.45 ? "dark" : "light";
  return null;
}

function bgDecls(bg: Background, o: Out, bp: Bp, ownColor: boolean, media?: MediaSizes, section = false): void {
  const c = colorCss(bg.color, true);
  if (c) o.self.push(`background-color:${c}`);
  const ink = ownColor ? null : inkFor(bg.color);
  if (ink === "dark") o.self.push("--ink:var(--fg0)", "--hc:var(--fg0)", "--muted:var(--muted0)", "--line:var(--line0)", "color:var(--fg0)");
  else if (ink === "light") o.self.push("--ink:#fff", "--ink-2:rgb(255 255 255/.84)", "--hc:#fff", "--muted:rgb(255 255 255/.72)", "--line:rgb(255 255 255/.18)", "--line-2:rgb(255 255 255/.32)", "color:#fff");
  const img = isImagePath(bg.img) && !sampleOf(bg.img) ? bg.img : null;
  const st = !img && isStock(bg.stock) ? bg.stock : null;
  if (st) {
    o.self.push(`background-image:url("${stockUrl(st, bp === "phone" ? 960 : 1600)}")`, "background-size:cover",
      `background-position:${int(bg.fx, 0, 100) ?? 50}% ${int(bg.fy, 0, 100) ?? 50}%`, "background-repeat:no-repeat");
  }
  const g = bg.grad;
  const gf = g ? colorCss(g.from, true) : null, gt = g ? colorCss(g.to, true) : null;
  const ang = g ? int(g.angle, 0, 359) : null;
  if (img) {
    o.self.push(`background-image:url("${img}")`);
    // Pre-sized copies (T303): browsers that know image-set() take the size of this breakpoint, others the picture.
    const set = bgImageSet(img, media, bp);
    if (set) o.self.push(`background-image:${set}`);
    o.self.push(`background-size:${bg.size === "contain" ? "contain" : bg.size === "auto" ? "auto" : "cover"}`);
    o.self.push(`background-position:${int(bg.fx, 0, 100) ?? 50}% ${int(bg.fy, 0, 100) ?? 50}%`);
    o.self.push("background-repeat:no-repeat");
    // A fixed picture only on desktop (phones repaint it badly and iOS ignores it).
    if (bg.fixed === true && bp === "desktop") o.self.push("background-attachment:fixed");
  } else if (!st && gf && gt && ang !== null) {
    // Spec 026 gaps: the design language has no gradients. An older draft's owner-set gradient renders as the theme's
    // surface role it stood for — a dark gradient as the theme's band, a light one as its sunken (section) or raised
    // (element) surface; the draft keeps the gradient, so switching back to it is never lossy.
    if (inkFor(g!.from) === "light") {
      o.self.push("background-color:var(--band)", "color:var(--band-ink)", "--ink:var(--band-ink)", "--ink-2:var(--band-ink-2)", "--muted:var(--band-muted)",
        "--line:var(--band-line)", "--line-2:var(--band-line-2)", "--hc:var(--band-ink)", "--surface:var(--band-surface)", "--sunken:var(--band-surface)",
        "--btn-bg:var(--btn-bg-dark)", "--btn-ink:var(--btn-ink-dark)", "--btn-bg-h:var(--btn-bg-dark)", "--brand-text:var(--brand-on-dark)");
    } else o.self.push(`background-color:var(${section ? "--sunken" : "--surface"})`);
  }
  const ov = colorCss(bg.overlay);
  const op = int(bg.ov, 0, 90);
  if (ov && op !== null && op > 0) {
    o.self.push("isolation:isolate");
    o.more.push(["::before", ['content:""', "position:absolute", "inset:0", "z-index:-1", "pointer-events:none", "border-radius:inherit", `background:${ov}`, `opacity:${op / 100}`]]);
    o.self.push("position:relative");
  }
}

/** Declarations of one breakpoint's style for a node of `kind` (`row` / `column` / `section` / item). */
function decls(s: StyleProps, node: Node, bp: Bp, media?: MediaSizes): Out {
  const o: Out = { self: [], more: [] };
  const kind = node.type;
  const p = (k: string, v: string | null) => {
    if (v !== null) o.self.push(`${k}:${v}`);
  };
  // Sections pad their inner box (the background stays full width); other nodes pad themselves.
  if (kind === "section") {
    const inner: string[] = [];
    for (const [k, css] of [["ps", "padding-inline-start"], ["pe", "padding-inline-end"]] as const) {
      const v = step(s[k]);
      if (v !== null) inner.push(`${css}:${v}`);
    }
    if (inner.length) o.more.push([">.in", inner]);
    p("padding-top", step(s.pt));
    p("padding-bottom", step(s.pb));
    const mw = int(s.maxw, 160, 1600);
    if (mw !== null) o.more.push([">.in", [`--maxw:${mw}px`]]);
  } else {
    p("padding-top", step(s.pt));
    p("padding-bottom", step(s.pb));
    p("padding-inline-start", step(s.ps));
    p("padding-inline-end", step(s.pe));
    const mw = int(s.maxw, 160, 1600);
    if (mw !== null) o.self.push(`max-width:${mw}px`, "width:100%", "margin-inline:var(--mi,0)");
  }
  p("margin-top", step(s.mt));
  p("margin-bottom", step(s.mb));
  const gap = step(s.gap);
  if (gap !== null) o.self.push(`--gap:${gap}`);
  if (s.w === "full") o.self.push("width:100%");
  else if (s.w === "auto") o.self.push("width:auto");
  else if (typeof s.w === "number" && s.w >= 10 && s.w <= 100) o.self.push(`width:${s.w}%`);
  p("min-height", int(s.minh, 0, 1200) !== null ? px(s.minh!) : null);
  if (int(s.minvh, 0, 100) !== null) o.self.push(`min-height:${s.minvh}vh`, `min-height:${s.minvh}svh`);
  if (s.align && ["start", "center", "end"].includes(s.align)) {
    o.self.push(`text-align:${s.align}`, `--jc:${ALIGN_FLEX[s.align]}`, `--ai:${ALIGN_FLEX[s.align]}`);
    if (kind === "section" || kind === "column" || kind === "row") o.self.push(`--mi:${s.align === "center" ? "auto" : s.align === "end" ? "auto 0" : "0 auto"}`);
  }
  if (s.valign && ALIGN_FLEX[s.valign]) {
    if (kind === "row") o.self.push(`align-items:${ALIGN_FLEX[s.valign]}`);
    else if (kind === "column" || kind === "section") o.self.push(`justify-content:${ALIGN_FLEX[s.valign] === "stretch" ? "space-between" : ALIGN_FLEX[s.valign]}`);
    if (kind === "section") o.self.push("display:flex", "flex-direction:column");
  }
  if (kind === "row" && typeof s.stack === "boolean") {
    const layout = typeof node.props?.layout === "string" && LAYOUTS[node.props.layout] ? node.props.layout : "1";
    o.self.push(`grid-template-columns:${s.stack ? "minmax(0,1fr)" : LAYOUTS[layout].map((f) => `minmax(0,${f}fr)`).join(" ")}`);
  }
  if (kind === "row" && s.reverse === true) o.self.push("display:flex", "flex-direction:column-reverse");
  if (int(s.order, 0, 12) !== null) o.self.push(`order:${s.order}`);
  if (s.hide === true) o.self.push("display:none!important");
  if (int(s.cols, 1, 4) !== null) o.self.push(`--c${bp === "desktop" ? "d" : bp === "tablet" ? "t" : "m"}:${s.cols}`);
  if (s.fs && FS[s.fs]) o.self.push(`font-size:${FS[s.fs]}`);
  if (s.fw && [400, 500, 600, 700, 800].includes(s.fw)) o.self.push(`font-weight:${s.fw}`);
  if (s.lh && LH[s.lh]) o.self.push(`line-height:${LH[s.lh]}`);
  const col = colorCss(s.color);
  if (col) o.self.push(`color:${col}`, `--fg:${col}`, `--hc:${col}`);
  if (s.bg && typeof s.bg === "object") bgDecls(s.bg, o, bp, !!col, media, kind === "section");
  const bw = int(s.bw, 0, 8);
  if (bw !== null) {
    o.self.push(`border:${bw}px ${s.bs === "dashed" ? "dashed" : "solid"} ${colorCss(s.bc) ?? "var(--line)"}`);
  } else if (s.bc && colorCss(s.bc)) o.self.push(`border-color:${colorCss(s.bc)}`);
  if (s.r && RADIUS[s.r]) o.self.push(`border-radius:${RADIUS[s.r]}`, "overflow:hidden");
  if (s.sh && SHADOW[s.sh]) o.self.push(`box-shadow:${SHADOW[s.sh]}`);
  // Spec 026: theme roles (font, aspect, frame, grade, rhythm, hairlines), never raw values.
  if (s.ff && FF[s.ff]) o.self.push(`font-family:${FF[s.ff]}`);
  if (s.ls && LS[s.ls]) o.more.push([":lang(en)", [`letter-spacing:${LS[s.ls]}`]]);
  if (s.tw === "balance" || s.tw === "pretty") o.self.push(`text-wrap:${s.tw}`);
  if (s.nums === "tabular") o.self.push("font-variant-numeric:tabular-nums lining-nums");
  if (typeof s.ar === "string" && /^\d{1,2}:\d{1,2}$/.test(s.ar)) o.self.push(`aspect-ratio:${s.ar.replace(":", "/")}`);
  if (s.mask && MASK[s.mask] !== undefined) o.self.push(`--img-r:${MASK[s.mask]}`, `border-radius:${MASK[s.mask]}`, "overflow:hidden");
  if (s.treat && TREAT[s.treat]) {
    o.self.push(`--img-f:${TREAT[s.treat]}`);
    if (s.treat === "duotone") o.more.push([" .ov", ["background:var(--brand)", "mix-blend-mode:color", "opacity:.85"]]);
  }
  if (s.pad && PAD[s.pad] !== undefined && kind === "section") o.self.push(`padding-block:${PAD[s.pad]}`);
  if (s.rule === "top" || s.rule === "both") o.self.push("border-top:1px solid var(--line)");
  if (s.rule === "bottom" || s.rule === "both") o.self.push("border-bottom:1px solid var(--line)");
  return o;
}

/** Fixed declarations of an element from its (validated) props: sizes, ratios, focal points. */
function propDecls(n: Node): Out {
  const o: Out = { self: [], more: [] };
  const p = n.props ?? {};
  if (n.type === "spacer") {
    const h = int(p.size, 4, 400) ?? 32;
    o.self.push(`height:${h}px`);
  } else if (n.type === "divider") {
    o.self.push(`border-top:${int(p.thickness, 1, 8) ?? 1}px ${p.line === "dashed" || p.line === "dotted" ? p.line : "solid"} var(--line-c,var(--line))`);
    o.self.push(`width:${int(p.width, 10, 100) ?? 100}%`);
  } else if (n.type === "icon") {
    const sz = int(p.size, 16, 128) ?? 40;
    o.self.push(`--isz:${sz}px`);
  } else if (n.type === "image") {
    const ratio = typeof p.ratio === "string" && /^\d+:\d+$/.test(p.ratio) ? p.ratio.replace(":", "/") : null;
    const img: string[] = [];
    if (ratio) img.push(`aspect-ratio:${ratio}`, `object-fit:${p.fit === "contain" ? "contain" : "cover"}`);
    if (int(p.fx, 0, 100) !== null || int(p.fy, 0, 100) !== null) img.push(`object-position:${int(p.fx, 0, 100) ?? 50}% ${int(p.fy, 0, 100) ?? 50}%`);
    if (img.length) o.more.push([" img", img]);
  } else if (n.type === "map") {
    o.self.push(`--mh:${int(p.height, 200, 800) ?? 360}px`);
  } else if (n.type === "logo") {
    o.self.push(`--lsz:${int(p.size, 24, 200) ?? 48}px`);
  } else if (n.type === "qr") {
    o.self.push(`--qsz:${int(p.size, 96, 320) ?? 160}px`);
  }
  return o;
}

/** A collector of the generated rules of one page. */
export class Sheet {
  private base: string[] = [];
  private media: Record<"tablet" | "phone", string[]> = { tablet: [], phone: [] };
  /** Node ids that got at least one rule (their element carries `class="i-<id>"`). */
  readonly styled = new Set<string>();

  /** `sizes`: the site's picture sizes (T303), for background `image-set()` per breakpoint. */
  private sizes?: MediaSizes;
  constructor(sizes?: MediaSizes) {
    this.sizes = sizes;
  }

  private push(bp: Bp, sel: string, o: Out): void {
    const out = bp === "desktop" ? this.base : this.media[bp];
    if (o.self.length) out.push(`${sel}{${o.self.join(";")}}`);
    for (const [suf, d] of o.more) if (d.length) out.push(`${sel}${suf}{${d.join(";")}}`);
  }

  /** Compiles one node (not its children). */
  node(n: Node): void {
    const sel = `.i-${n.id}`;
    const st: Style = n.style ?? {};
    let any = false;
    const fixed = propDecls(n);
    if (fixed.self.length || fixed.more.length) {
      this.push("desktop", sel, fixed);
      any = true;
    }
    for (const bp of ["desktop", "tablet", "phone"] as const) {
      const s = st[bp];
      if (!s || typeof s !== "object") continue;
      const o = decls(s, n, bp, this.sizes);
      if (o.self.length || o.more.length) {
        this.push(bp, sel, o);
        any = true;
      }
    }
    // A desktop background picture that tablet / phone do not replace still gets their smaller size.
    const img = st.desktop?.bg?.img;
    if (typeof img === "string" && MEDIA_PATH.test(img)) {
      for (const bp of ["tablet", "phone"] as const) {
        if (st[bp]?.bg !== undefined) continue;
        const set = bgImageSet(img, this.sizes, bp);
        if (set) {
          this.push(bp, sel, { self: [`background-image:${set}`], more: [] });
          any = true;
        }
      }
    }
    if (typeof st.delay === "number" && Number.isInteger(st.delay) && st.delay > 0 && st.delay <= 1200) {
      this.base.push(`${sel}{animation-delay:${st.delay}ms}`);
      any = true;
    }
    // Custom code with a fixed height: one height per breakpoint (desktop cascades down).
    if (n.type === "code" && n.props?.height === "fixed") {
      for (const bp of ["desktop", "tablet", "phone"] as const) {
        const h = int(n.props[`h_${bp}`], 40, 4000);
        if (h !== null) {
          this.push(bp, sel, { self: [], more: [[" iframe", [`height:${h}px`]]] });
          any = true;
        }
      }
    }
    if (any) this.styled.add(n.id);
  }

  /** Compiles a tree (a section and everything in it). */
  tree(n: Node): void {
    this.node(n);
    for (const c of n.children ?? []) this.tree(c);
  }

  css(): string {
    let out = this.base.join("");
    for (const bp of ["tablet", "phone"] as const) {
      if (this.media[bp].length) out += `@media ${BP_MEDIA[bp]}{${this.media[bp].join("")}}`;
    }
    return out;
  }
}

/** The generated rules of one section (the editor's canvas shows a section with its own styles). */
export function nodeCss(n: Node): string {
  const s = new Sheet();
  s.tree(n);
  return s.css();
}
