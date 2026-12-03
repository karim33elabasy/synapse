// Atelier «أتيليه — راقي وهادي» (spec 026 art-direction § 2): editorial. Ivory paper, Noto Naskh display headings with
// one accent word, hairline lists, arched photos, numbers in a serif (Fraunces). For cosmetic dentistry, derma,
// plastic, single-doctor premium clinics. Reference: design-research/mock/out/atelier-*.png.

import type { ThemeDef } from "./types.ts";

export const atelier: ThemeDef = {
  key: "atelier",
  name: { ar: "أتيليه — راقي وهادي", en: "Atelier — calm and refined" },
  tagline: { ar: "تحريري: ورق عاجي، عناوين نسخ، خطوط رفيعة، صور بأقواس، أرقام بخط سيريف.", en: "Editorial: ivory paper, Naskh headings, hairline lists, arched photos, serif numbers." },
  for: { ar: "تجميل الأسنان، الجلدية، التجميل، عيادة دكتور واحد", en: "Cosmetic dentistry, derma, plastic, single-doctor premium" },
  fonts: { head: "naskh", body: "plex", num: "fraunces", latin: "fraunces" },
  bodyWeights: [400, 500],
  preload: ["naskh-ar.woff2", "plex-ar-400.woff2"],
  scale: {
    display: { d: 84, p: 40, w: 600, lh: [1.22, 1.05] },
    h2: { d: 50, p: 30, w: 600, lh: [1.3, 1.1] },
    h3: { d: 26, p: 22, w: 600, lh: [1.4, 1.3] },
    lead: { d: 19, p: 17, w: 400, lh: [1.75, 1.6] },
    body: { d: 17, p: 16, w: 400, lh: [1.75, 1.6] },
    small: { d: 14, p: 13, w: 400, lh: [1.6, 1.5] },
    label: { d: 14, p: 13, w: 400, lh: [1.4, 1.4] },
    num: { d: 64, p: 34, w: 400, lh: [1, 1] },
  },
  tracking: "-.01em",
  container: 1280,
  rhythm: { tight: [40, 28], normal: [96, 64], airy: [144, 88] },
  radius: { sm: "999px", md: "20px", lg: "28px", btn: "999px", arch: "999px 999px 28px 28px" },
  line: { alpha: 0.1, width: 1 },
  elevation: { float: "0 30px 60px -30px rgb(40 30 20 / .35)", card: "0 30px 60px -36px rgb(40 30 20 / .28)" },
  neutrals: {
    dark: false, hueBias: 70, chroma: 0.008,
    bg: "#f6f2ec", surface: "#fffdf9", sunken: "#efe9df", ink: "#1d1b18", ink2: "#4a463f", muted: "#67625a", line: "#e3dcd0",
    band: "#1d1b18", bandInk: "#f3efe7",
  },
  brand: { default: "#1f4a43", accent: "#b4673e", fit: { l: [0.3, 0.46], c: [0.03, 0.09] }, button: "ink" },
  image: {
    grade: "saturate(.78) contrast(1.02) sepia(.08)",
    portrait: "saturate(.7) sepia(.1) contrast(1.02)",
    overlay: "linear-gradient(0deg,rgb(29 27 24/.55),transparent 45%)",
    grain: 0,
    mask: "arch",
    ratios: { hero: "4:5", side: "3:2", doctor: "4:5" },
  },
  plates: { default: "arch", hero: "arch", doctor: "mono" },
  icons: "light",
  motion: { rise: 12, dur: 400, stagger: 60, heroScale: true },
  buttons: "pill",
  compose: {
    eyebrow: "rule",
    header: "split",
    services: "list_ruled",
    doctors: "grid",
    hero: "hero_editorial",
    phoneBar: "bar",
    notes: "7/5 hero with an arched photo or arch plate and one floating card; hairline proof row; services as ruled rows with serif numbers and «يبدأ من» prices; doctors as 4:5 portraits (mono plate without a photo); section numbers «01 — الخدمات» in Fraunces italic; ink buttons, the brand only on one word.",
  },
  vars: { "--fs-pf": "30px", "--fs-stat": "clamp(40px,4vw,60px)", "--ghost": "rgb(29 27 24/.06)", "--rule-strong": "var(--ink)", "--fw-brand": "700", "--fs-brand": "28px", "--fs-nav": "15px", "--hd-h": "84px" },
  css: `
.th-atelier .e-image img,.th-atelier .e-card>img,.th-atelier .gal-it img,.th-atelier .e-slides img{filter:var(--grade)!important}
.th-atelier .eb::before{content:"";flex:none;width:28px;height:1px;background:var(--ink-2)}
.th-atelier .eb.num::before{display:none}
.th-atelier .eb.num{gap:.5rem;font:italic 400 18px/1 var(--f-latin);color:var(--accent-text)}
.th-atelier .eb.num .n{font-style:italic}
.th-atelier .brand-name{letter-spacing:-.01em}
.th-atelier .brand .mk{display:none}
.th-atelier .pf b{font-weight:500}
.th-atelier .pf b .ar{font-family:var(--f-head);font-size:.8em}
.th-atelier .sv-row h3{font-weight:600}
.th-atelier .price b{font-family:var(--f-body);font-weight:500}
.th-atelier .dr-card h3{font-size:24px}
.th-atelier .e-callout .v{font-size:22px}
.th-atelier .sv-tile .ti,.th-atelier .sv-card .ti{background:none;border:1px solid var(--line-2)}
.th-atelier .ft .wm{font-size:36px}
.th-atelier .acc{color:var(--brand-text)}
.th-atelier .ph .pl-mono .ltr-big{font-weight:400;font-size:clamp(2.5rem,28cqi,6.5rem)}
`,
};
