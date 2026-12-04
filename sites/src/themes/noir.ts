// Noir «نوار — فخم» (spec 026 art-direction § 2): near-black, champagne accent, Alexandria thin / bold contrast,
// Instrument Serif numerals and caps, cinematic monochrome photos with grain and a directional gradient, one glowing
// feature card, a floating phone bar. For luxury dental / derma, Hollywood smile, hair and plastic surgery.
// Reference: design-research/mock/out/noir-*.png.

import type { ThemeDef } from "./types.ts";

export const noir: ThemeDef = {
  key: "noir",
  name: { ar: "نوار — فخم", en: "Noir — luxury" },
  tagline: { ar: "أسود دافي ولمسة شامبين، عناوين رفيعة وتقيلة، أرقام سيريف، صور أبيض وأسود سينمائية.", en: "Near-black and champagne, thin / bold headings, serif numerals, cinematic monochrome photos." },
  for: { ar: "تجميل الأسنان والجلدية الفاخر، ابتسامة هوليوود، الشعر والتجميل", en: "Luxury dental / derma, Hollywood smile, hair and plastic" },
  fonts: { head: "alexandria", body: "plex", num: "instrument", latin: "instrument" },
  bodyWeights: [300, 400],
  preload: ["alexandria-ar.woff2", "plex-ar-400.woff2"],
  scale: {
    display: { d: 116, p: 44, w: [200, 700], lh: [1.22, 1.0] },
    h2: { d: 60, p: 32, w: [300, 700], lh: [1.25, 1.05] },
    h3: { d: 30, p: 24, w: 600, lh: [1.35, 1.2] },
    lead: { d: 19, p: 16, w: 300, lh: [1.75, 1.6] },
    body: { d: 16, p: 16, w: 400, lh: [1.75, 1.6] },
    small: { d: 14, p: 13.5, w: 400, lh: [1.6, 1.5] },
    label: { d: 15, p: 14, w: 400, lh: [1, 1] },
    num: { d: 64, p: 44, w: 400, lh: [1, 1] },
  },
  tracking: "-.02em",
  container: 1320,
  rhythm: { tight: [48, 32], normal: [120, 72], airy: [160, 96] },
  radius: { sm: "999px", md: "26px", lg: "28px", btn: "999px", arch: "999px 999px 28px 28px" },
  line: { alpha: 0.12, width: 1 },
  elevation: { float: "0 30px 60px -24px rgb(0 0 0 / .7)", card: "none" },
  neutrals: {
    dark: true, hueBias: 70, chroma: 0.006,
    bg: "#0f0e0d", surface: "#1d1b19", sunken: "#171615", ink: "#f3eee6", ink2: "#c9c1b5", muted: "#968e82", line: "#2e2c29",
    band: "#171615", bandInk: "#f3eee6",
  },
  brand: { default: "#d7b57a", accent: "#d7b57a", fit: { l: [0.74, 0.82], c: [0.05, 0.1] }, button: "brand" },
  image: {
    grade: "grayscale(1) contrast(1.08) brightness(.8)",
    portrait: "grayscale(.85) contrast(1.05) brightness(.92)",
    overlay: "linear-gradient(270deg,rgb(15 14 13/.9) 0%,rgb(15 14 13/.72) 38%,rgb(15 14 13/.12) 68%,rgb(15 14 13/.28) 100%),linear-gradient(0deg,#0f0e0d 0%,transparent 30%)",
    grain: 0.14,
    mask: "round",
    ratios: { hero: "16:9", side: "4:5", doctor: "4:5" },
  },
  plates: { default: "grain", hero: "grain", doctor: "mono" },
  icons: "light",
  motion: { rise: 12, dur: 400, stagger: 60, heroScale: true },
  buttons: "pill",
  compose: {
    eyebrow: "caps",
    header: "split",
    services: "photo_cards",
    doctors: "spotlight",
    hero: "hero_cinematic",
    phoneBar: "floating",
    notes: "Full-bleed monochrome hero (grain plate without a photo) with a directional gradient from the text side; H1 in two weights (thin line + **bold line**); champagne only on one word, the primary button and the caps labels; stats in Instrument Serif on hairlines; numbered treatment cards with one glowing feature; doctor spotlight with a quote.",
  },
  vars: {
    "--fs-pf": "64px", "--fs-stat": "clamp(44px,4.6vw,64px)", "--ghost": "rgb(243 238 230/.08)", "--rule-strong": "var(--line)",
    "--fw-brand": "300", "--fs-brand": "22px", "--fs-nav": "15px", "--hd-h": "88px",
    "--glow": "radial-gradient(circle,rgb(215 181 122/.28),transparent 65%)", "--feat-line": "rgb(215 181 122/.35)",
  },
  css: `
.th-noir .e-image img,.th-noir .e-card>img,.th-noir .gal-it img,.th-noir .e-slides img{filter:var(--grade)!important}
.th-noir .eb{font-family:var(--f-latin);letter-spacing:.2em;text-transform:uppercase;color:var(--brand-text)}
html:lang(ar) .th-noir .eb{letter-spacing:.02em;font-family:var(--f-body);font-weight:300}
.th-noir .eb .n{letter-spacing:.1em}
.th-noir h1 b,.th-noir h2 b{display:block}
.th-noir .brand-name{font-weight:300;letter-spacing:.02em}
.th-noir .brand-name b{font-weight:700}
.th-noir .brand .mk{display:none}
.th-noir .sv-card.feat{background:#1f1a14}
.th-noir .sv-card .ti{width:auto;height:auto;place-items:start;border:0;border-radius:0;color:var(--muted)}
.th-noir .sv-card .no{inset-inline-end:1.85rem;top:1.85rem;font-size:2.25rem;line-height:1;color:color-mix(in srgb,var(--ink) 28%,transparent)}
.th-noir .pf b{font-weight:400}
.th-noir .pf b small,.th-noir .stt b small{color:var(--brand-text);font-size:18px}
.th-noir .pf li{padding-inline-start:1.75rem;border-inline-start:1px solid var(--line);border-inline-end:0;margin-inline-end:0;padding-inline-end:0}
.th-noir .pf li:first-child{border:0;padding-inline-start:0}
.th-noir .pf{grid-template-columns:repeat(var(--pfn,3),minmax(0,1fr));width:100%}
.th-noir .ft{border-top:1px solid var(--line)}
.th-noir .e-quote blockquote{font-weight:300}
.th-noir .dr-spot .ph::after{background:linear-gradient(0deg,rgb(15 14 13/.7),transparent 40%)}
.th-noir .chip-r:has(input:checked){background:var(--brand);border-color:var(--brand);color:var(--brand-ink)}
.th-noir .ph .pl-mono .ltr-big{font-weight:300;font-size:clamp(2.5rem,24cqi,5.5rem)}.th-noir .ph .pl-mono::after{inset:1rem;border-color:color-mix(in srgb,var(--plate-letter) 32%,transparent)}
`,
};
