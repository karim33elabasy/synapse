// Warm «دافي — عائلي» (spec 026 art-direction § 2): soft cream, rounded geometric headings (Baloo Bhaijaan 2) over
// Rubik, sage and terracotta, big radius, a hand-drawn underline under the accent word — friendly without cartoons.
// For pediatrics, family dentistry, physio, nutrition.

import type { ThemeDef } from "./types.ts";

export const warm: ThemeDef = {
  key: "warm",
  name: { ar: "دافي — عائلي", en: "Warm — family" },
  tagline: { ar: "كريمي وناعم: عناوين مدوّرة، ألوان ميرمية وطوبي، أركان كبيرة، خط تحت الكلمة المهمة.", en: "Soft cream, rounded headings, sage and terracotta, big radius, a hand-drawn underline." },
  for: { ar: "الأطفال، أسنان العيلة، العلاج الطبيعي، التغذية", en: "Pediatrics, family dentistry, physio, nutrition" },
  fonts: { head: "baloo", body: "rubik", num: "rubik", latin: "baloo" },
  bodyWeights: [400, 500],
  preload: ["baloo-ar.woff2", "rubik-ar.woff2"],
  scale: {
    display: { d: 64, p: 38, w: 700, lh: [1.25, 1.05] },
    h2: { d: 44, p: 28, w: 700, lh: [1.3, 1.1] },
    h3: { d: 22, p: 19, w: 600, lh: [1.4, 1.3] },
    lead: { d: 19, p: 17, w: 400, lh: [1.75, 1.6] },
    body: { d: 17, p: 16, w: 400, lh: [1.75, 1.6] },
    small: { d: 14, p: 13.5, w: 400, lh: [1.6, 1.5] },
    label: { d: 14, p: 13.5, w: 600, lh: [1.4, 1.4] },
    num: { d: 52, p: 32, w: 600, lh: [1, 1] },
  },
  tracking: "-.01em",
  container: 1280,
  rhythm: { tight: [40, 28], normal: [96, 64], airy: [136, 88] },
  radius: { sm: "16px", md: "28px", lg: "40px", btn: "999px", arch: "40px" },
  line: { alpha: 0.1, width: 1 },
  elevation: { float: "0 18px 40px -24px rgb(90 60 30 / .35)", card: "0 18px 40px -28px rgb(90 60 30 / .3)" },
  neutrals: {
    dark: false, hueBias: 75, chroma: 0.012,
    bg: "#fbf6ef", surface: "#ffffff", sunken: "#f4ece1", ink: "#2b2622", ink2: "#55504a", muted: "#716a61", line: "#eee4d6",
    band: "#2f4a40", bandInk: "#fbf6ef",
  },
  brand: { default: "#3f7d6b", accent: "#d9774b", fit: { l: [0.42, 0.55], c: [0.05, 0.12] }, button: "brand" },
  image: {
    grade: "saturate(.9) sepia(.05)",
    portrait: "saturate(.9)",
    overlay: "linear-gradient(0deg,rgb(43 38 34/.5),transparent 45%)",
    grain: 0.04,
    mask: "blob",
    ratios: { hero: "1:1", side: "4:3", doctor: "1:1" },
  },
  plates: { default: "rings", hero: "rings", doctor: "mono" },
  icons: "duotone",
  motion: { rise: 12, dur: 400, stagger: 60, heroScale: false },
  buttons: "pill",
  compose: {
    eyebrow: "label",
    header: "stacked",
    services: "bento",
    doctors: "grid",
    hero: "hero_editorial",
    phoneBar: "bar",
    notes: "Rounded, roomy, friendly: blob-masked square photo or rings plate, one terracotta underline under the accent word, duotone icons at 24 px inline (never in a tinted circle), soft cards with 28 px radius, doctors as square portraits.",
  },
  vars: { "--fs-pf": "30px", "--fs-stat": "clamp(38px,3.8vw,56px)", "--ghost": "rgb(63 125 107/.08)", "--rule-strong": "var(--line)", "--fw-brand": "700", "--fs-brand": "24px", "--fs-nav": "15.5px", "--hd-h": "80px" },
  // Fix round 5 (CRITIQUE5 P2): the hand-drawn underline once per page (the H1); a section heading's accent word is coloured.
  css: `
.th-warm .eb{color:var(--accent-text)}
.th-warm .eb.num .n{display:none}
.th-warm h1 .acc,.th-warm h2 .acc{position:relative;color:var(--ink);z-index:0;white-space:nowrap}
.th-warm h1:has(.acc),.th-warm h2:has(.acc){line-height:max(var(--lhh,1.3),1.4)}
.th-warm h2 .acc{color:var(--accent-text)}
.th-warm h1 .acc::after{content:"";position:absolute;z-index:-1;inset-inline:-.08em;bottom:-.02em;height:.26em;background:var(--accent);opacity:.85;-webkit-mask:var(--squiggle) no-repeat center/100% 100%;mask:var(--squiggle) no-repeat center/100% 100%}
.th-warm .brand .mk{border-radius:50%}
.th-warm .sv-tile .ti{background:var(--brand-soft)}
.th-warm .sv-bento .feat .sv-tile{background:var(--brand);border-color:var(--brand)}
.th-warm .dr-card .ph{border-radius:var(--r-lg)}
.th-warm .fm{border-radius:var(--r-md)}
.th-warm .ts-list .tst{border:0;border-radius:var(--r-lg);background:var(--sunken);padding:clamp(1.5rem,3vw,2rem)}
.th-warm .sf-sunken .ts-list .tst,.th-warm .sf-soft .ts-list .tst{background:var(--bg)}
.th-warm .ts-list .tst blockquote::before{content:"\\201D";height:.6em;font:700 3em/1 var(--f-head);color:var(--accent)}
.th-warm .tst figcaption{display:flex;flex-wrap:wrap;align-items:baseline;gap:.15rem .6rem;padding-top:.85rem;border-top:1px dashed var(--line-2)}
.th-warm .tst figcaption b{font-weight:700;color:var(--ink)}.th-warm .tst figcaption .tr{display:inline;margin:0}
.th-warm .ph .pl-mono .ltr-big{font-weight:600;font-size:clamp(2.5rem,30cqi,6.5rem)}.th-warm .ph .pl-mono::after{border-style:dashed}
`,
};
