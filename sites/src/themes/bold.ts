// Bold «جريء — عروض وإعلانات» (spec 026 art-direction § 2): high contrast black and white with one saturated accent,
// Alexandria 800–900 headings, oversized prices, sticker badges, 2 px rules instead of shadows, before / after first.
// For ad landing pages, laser and whitening offers, hair transplant.

import type { ThemeDef } from "./types.ts";

export const bold: ThemeDef = {
  key: "bold",
  name: { ar: "جريء — عروض وإعلانات", en: "Bold — offers and ads" },
  tagline: { ar: "تباين عالي أبيض وأسود ولون واحد قوي، أسعار كبيرة، ستيكرات، قبل وبعد أولًا.", en: "High-contrast black and white with one saturated accent, oversized prices, stickers, before / after first." },
  for: { ar: "صفحات الإعلانات، عروض الليزر والتبييض، زراعة الشعر", en: "Ad landing pages, laser and whitening offers, hair transplant" },
  fonts: { head: "alexandria", body: "plex", num: "alexandria", latin: "alexandria" },
  bodyWeights: [400, 600],
  preload: ["alexandria-ar.woff2", "plex-ar-400.woff2"],
  scale: {
    display: { d: 88, p: 44, w: 900, lh: [1.22, 1.0] },
    h2: { d: 56, p: 32, w: 800, lh: [1.25, 1.05] },
    h3: { d: 24, p: 20, w: 800, lh: [1.35, 1.2] },
    lead: { d: 20, p: 17, w: 500, lh: [1.7, 1.55] },
    body: { d: 16, p: 16, w: 400, lh: [1.7, 1.6] },
    small: { d: 13.5, p: 13, w: 400, lh: [1.6, 1.5] },
    label: { d: 13, p: 13, w: 800, lh: [1.4, 1.4] },
    num: { d: 96, p: 44, w: 900, lh: [1, 1] },
  },
  tracking: "-.03em",
  container: 1280,
  rhythm: { tight: [36, 24], normal: [88, 56], airy: [128, 80] },
  radius: { sm: "8px", md: "12px", lg: "12px", btn: "10px", arch: "12px" },
  line: { alpha: 1, width: 2 },
  elevation: { float: "6px 6px 0 var(--ink)", card: "none" },
  neutrals: {
    dark: false, hueBias: 20, chroma: 0.004,
    bg: "#ffffff", surface: "#f4f4f2", sunken: "#f4f4f2", ink: "#0d0d0d", ink2: "#333333", muted: "#5c5c5c", line: "#0d0d0d",
    band: "#0d0d0d", bandInk: "#ffffff",
  },
  brand: { default: "#e0234e", accent: "#ffd23f", fit: { l: [0.5, 0.62], c: [0.16, 0.26] }, button: "brand" },
  image: {
    grade: "contrast(1.05)",
    portrait: "contrast(1.05) saturate(.95)",
    overlay: "linear-gradient(0deg,rgb(13 13 13/.75),transparent 55%)",
    grain: 0,
    mask: "none",
    ratios: { hero: "1:1", side: "16:9", doctor: "1:1" },
  },
  plates: { default: "stripe", hero: "stripe", doctor: "mono" },
  icons: "bold",
  motion: { rise: 12, dur: 300, stagger: 60, heroScale: false },
  buttons: "rect",
  compose: {
    eyebrow: "sticker",
    header: "statement",
    services: "list_ruled",
    doctors: "grid",
    hero: "hero_offer",
    phoneBar: "bar",
    notes: "The price is the headline: old price struck, a −% sticker rotated −4°, validity date, instalments line, WhatsApp primary; black 2 px rules instead of shadows; before / after high on the page; one saturated accent and pure black / white.",
  },
  vars: {
    "--fs-pf": "36px", "--fs-stat": "clamp(44px,5vw,80px)", "--fs-offer": "clamp(56px,8vw,120px)", "--ghost": "rgb(13 13 13/.07)", "--rule-strong": "var(--ink)",
    "--fw-brand": "900", "--fs-brand": "22px", "--fs-nav": "15px", "--hd-h": "72px", "--line-2": "#0d0d0d",
  },
  css: `
.th-bold .poster .e-heading.lv-h1,.th-bold .poster h1{font-size:clamp(2.75rem,8.2vw,8.5rem);line-height:1.22;max-width:none}
html:lang(en) .th-bold .poster .e-heading.lv-h1,html:lang(en) .th-bold .poster h1{line-height:1.02;letter-spacing:-.015em}
.th-bold .poster .of-card{box-shadow:10px 10px 0 var(--ink);border-width:3px}
.th-bold .poster .e-image{border:3px solid var(--ink);box-shadow:-14px 14px 0 var(--accent);border-radius:0;overflow:hidden}
.th-bold .poster .e-image img{border-radius:0}
.th-bold .poster .sv-list{border-top:3px solid var(--ink)}
.th-bold .poster .sv-list li{border-bottom:2px solid var(--ink)}
.th-bold .poster .sv-row{grid-template-columns:3rem minmax(0,1fr) auto 3rem;padding-block:1.35rem}
.th-bold .poster .sv-row h3{font-size:clamp(1.25rem,2.1vw,1.85rem);font-weight:900}
.th-bold .poster .sv-row .price b{font-size:clamp(1.7rem,3.4vw,3rem);font-weight:900;line-height:1}
.th-bold .poster .sv-row .n{font-weight:900;color:var(--ink)}
.th-bold .poster .sv-row .go-c{width:3rem;height:3rem;background:var(--accent);border:2px solid var(--ink);color:#0d0d0d}
.th-bold .eb{align-self:flex-start;padding:.3rem .65rem;border-radius:4px;background:var(--ink);color:var(--bg);font-weight:800}
html:lang(en) .th-bold .eb{text-transform:uppercase;letter-spacing:.06em}
.th-bold .eb.num .n{color:var(--accent)}
.th-bold .sf-dark .eb,.th-bold .sf-ink .eb{background:var(--accent);color:#0d0d0d}
.th-bold .e-card,.th-bold .sv-tile,.th-bold .dr-row,.th-bold .br-card,.th-bold .br-row,.th-bold .fm,.th-bold .of-card,.th-bold .sv-card{border-width:2px;border-color:var(--ink)}
.th-bold .fm{box-shadow:6px 6px 0 var(--ink)}
.th-bold .btn-p{box-shadow:3px 3px 0 var(--ink)}
.th-bold .btn-p:hover{transform:translate(-1px,-1px);box-shadow:4px 4px 0 var(--ink)}
.th-bold .btn-o,.th-bold .btn-wa{border-width:2px;border-color:var(--ink)}
.th-bold .sv-list{border-top-width:2px}
.th-bold .sticker{background:var(--accent);color:#0d0d0d;border:2px solid var(--ink)}
.th-bold .price b{font-weight:900}
.th-bold .tag{background:var(--accent);color:#0d0d0d}
.th-bold .brand-name{text-transform:none;letter-spacing:-.02em}
.th-bold .acc{color:var(--brand-text)}
.th-bold .qa summary::after{border-width:2px;border-color:var(--ink)}
.th-bold input,.th-bold select,.th-bold textarea{border-width:2px}
`,
};
