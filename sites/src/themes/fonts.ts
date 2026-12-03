// Self-hosted font families of the design language (spec 026 § 2.1). All SIL OFL 1.1 (licences in sites/fonts/v3/
// licenses), subset to Arabic (`-ar`) or Latin + digits + punctuation (`-la`) WOFF2 by sites/tools/fonts_subset.py,
// uploaded to R2 `synapse-sites/fonts/<file>` and served at `/_fonts/<file>` (same origin, `font-src 'self'`).
// `unicode-range` splits each face so a page only downloads what its text uses; `font-display: swap` with a metric
// fallback face (`<Family> fb`, ascent / descent / size overrides) so the swap does not move the hero.

export const AR_RANGE = "U+0600-06FF,U+0750-077F,U+08A0-08FF,U+200C-200F,U+FB50-FDFF,U+FE70-FEFF";
export const LA_RANGE = "U+0000-00FF,U+0131,U+0152-0153,U+02C6,U+02DA,U+02DC,U+2000-206F,U+20AC,U+2122,U+2190-2193,U+2212,U+2605";

export interface FontFile {
  file: string;
  range: "ar" | "la";
  /** A weight, or a variable range `"400 600"`. */
  w: string;
  italic?: boolean;
  /** Bytes (budget test). */
  bytes: number;
}
export interface Family {
  family: string;
  /** Generic fallback stack after the metric fallback. */
  generic: string;
  files: FontFile[];
  /** Metric fallback (percent): ascent, descent, size adjust; local fonts it is drawn from. */
  fb: { ascent: number; descent: number; size: number; local: string[] };
}

const plex = (w: number, ar: number, la: number): FontFile[] => [
  { file: `plex-ar-${w}.woff2`, range: "ar", w: String(w), bytes: ar },
  { file: `plex-la-${w}.woff2`, range: "la", w: String(w), bytes: la },
];

/** Sizes in bytes of the files in sites/fonts/v3 (checked by a test against the files). */
export const FAMILIES: Record<string, Family> = {
  readex: {
    family: "Readex Pro", generic: "system-ui,sans-serif",
    files: [{ file: "readex-ar.woff2", range: "ar", w: "400 600", bytes: 14768 }, { file: "readex-la.woff2", range: "la", w: "400 600", bytes: 15864 }],
    fb: { ascent: 100, descent: 25, size: 104, local: ["Arial", "Tahoma"] },
  },
  alexandria: {
    family: "Alexandria", generic: "system-ui,sans-serif",
    files: [{ file: "alexandria-ar.woff2", range: "ar", w: "200 900", bytes: 23804 }, { file: "alexandria-la.woff2", range: "la", w: "200 900", bytes: 20940 }],
    fb: { ascent: 97, descent: 25, size: 106, local: ["Arial", "Tahoma"] },
  },
  naskh: {
    family: "Noto Naskh Arabic", generic: "serif",
    files: [{ file: "naskh-ar.woff2", range: "ar", w: "500 700", bytes: 28484 }],
    fb: { ascent: 107, descent: 63, size: 100, local: ["Times New Roman", "Traditional Arabic"] },
  },
  baloo: {
    family: "Baloo Bhaijaan 2", generic: "system-ui,sans-serif",
    files: [{ file: "baloo-ar.woff2", range: "ar", w: "500 800", bytes: 25080 }, { file: "baloo-la.woff2", range: "la", w: "500 800", bytes: 26060 }],
    fb: { ascent: 108, descent: 63, size: 98, local: ["Arial", "Tahoma"] },
  },
  rubik: {
    family: "Rubik", generic: "system-ui,sans-serif",
    files: [{ file: "rubik-ar.woff2", range: "ar", w: "400 600", bytes: 19612 }, { file: "rubik-la.woff2", range: "la", w: "400 600", bytes: 25272 }],
    fb: { ascent: 94, descent: 25, size: 102, local: ["Arial", "Tahoma"] },
  },
  fraunces: {
    family: "Fraunces", generic: "Georgia,serif",
    files: [{ file: "fraunces-la.woff2", range: "la", w: "300 600", bytes: 27776 }],
    fb: { ascent: 98, descent: 26, size: 100, local: ["Georgia", "Times New Roman"] },
  },
  instrument: {
    family: "Instrument Serif", generic: "Georgia,serif",
    files: [
      { file: "instrument-la.woff2", range: "la", w: "400", bytes: 11788 },
      { file: "instrument-la-italic.woff2", range: "la", w: "400", italic: true, bytes: 12476 },
    ],
    fb: { ascent: 99, descent: 31, size: 90, local: ["Georgia", "Times New Roman"] },
  },
  plex: {
    family: "IBM Plex Sans Arabic", generic: "system-ui,sans-serif",
    files: [...plex(300, 14576, 11400), ...plex(400, 13604, 10652), ...plex(500, 14528, 11452), ...plex(600, 14460, 11596)],
    fb: { ascent: 108, descent: 42, size: 100, local: ["Arial", "Tahoma"] },
  },
};

/** `font-family` value of a role: the family, its metric fallback, then the generic stack. */
export function stack(key: string, then?: string): string {
  const f = FAMILIES[key];
  if (!f) return "system-ui,sans-serif";
  return `"${f.family}"${then ? `,"${FAMILIES[then]?.family ?? then}"` : ""},"${f.family} fb",${f.generic}`;
}

/** The files a theme's page may load: the given families (body: only the listed weights). */
export function filesOf(families: { key: string; weights?: number[] }[]): FontFile[] {
  const out: FontFile[] = [];
  const seen = new Set<string>();
  for (const { key, weights } of families) {
    for (const f of FAMILIES[key]?.files ?? []) {
      if (weights && !weights.includes(Number(f.w))) continue;
      if (seen.has(f.file)) continue;
      seen.add(f.file);
      out.push(f);
    }
  }
  return out;
}

/** `@font-face` rules: the files (unicode-range per subset, swap) and one metric fallback per family. */
export function faceCss(families: { key: string; weights?: number[] }[]): string {
  let out = "";
  const done = new Set<string>();
  for (const { key, weights } of families) {
    const fam = FAMILIES[key];
    if (!fam) continue;
    for (const f of fam.files) {
      if (weights && !weights.includes(Number(f.w))) continue;
      const id = f.file;
      if (done.has(id)) continue;
      done.add(id);
      out += `@font-face{font-family:"${fam.family}";font-style:${f.italic ? "italic" : "normal"};font-weight:${f.w};font-display:swap;` +
        `src:url("/_fonts/${f.file}") format("woff2");unicode-range:${f.range === "ar" ? AR_RANGE : LA_RANGE}}`;
    }
    if (!done.has("fb:" + key)) {
      done.add("fb:" + key);
      out += `@font-face{font-family:"${fam.family} fb";src:${fam.fb.local.map((l) => `local("${l}")`).join(",")};` +
        `ascent-override:${fam.fb.ascent}%;descent-override:${fam.fb.descent}%;line-gap-override:0%;size-adjust:${fam.fb.size}%}`;
    }
  }
  return out;
}
