// Clinical «عيادة — نظيف وواضح» (spec 026 art-direction § 2, the default theme): systematic. White and cool
// neutrals, Readex Pro headings, the booking widget first, bento services with one dark feature tile, doctor cards with
// the next free slot. For multi-specialty centres, chains, hospitals, IVF, eye, physio. Works with no photo at all
// (rings / grid art plates). Reference: design-research/mock/out/clinical-*.png.

import type { ThemeDef } from "./types.ts";

export const clinical: ThemeDef = {
  key: "clinical",
  name: { ar: "عيادة — نظيف وواضح", en: "Clinical — clean and clear" },
  tagline: { ar: "منظّم: أبيض ورمادي بارد، عناوين ريدكس، الحجز أولًا، خدمات بنتو، كروت أطباء بأقرب ميعاد.", en: "Systematic: white and cool greys, Readex headings, booking first, bento services, doctor cards with the next slot." },
  for: { ar: "المراكز متعددة التخصصات، السلاسل، المستشفيات، الحقن المجهري، العيون، العلاج الطبيعي", en: "Multi-specialty centres, chains, hospitals, IVF, eye, physio" },
  fonts: { head: "readex", body: "plex", num: "readex", latin: "readex", label: "readex" },
  bodyWeights: [400, 500],
  preload: ["readex-ar.woff2", "plex-ar-400.woff2"],
  scale: {
    display: { d: 60, p: 34, w: 600, lh: [1.25, 1.05] },
    h2: { d: 40, p: 28, w: 600, lh: [1.3, 1.1] },
    h3: { d: 19, p: 17, w: 600, lh: [1.4, 1.3] },
    lead: { d: 18, p: 16, w: 400, lh: [1.75, 1.6] },
    body: { d: 16, p: 16, w: 400, lh: [1.7, 1.6] },
    small: { d: 13.5, p: 13, w: 400, lh: [1.6, 1.5] },
    label: { d: 13, p: 13, w: 600, lh: [1.4, 1.4] },
    num: { d: 56, p: 30, w: 600, lh: [1, 1] },
  },
  tracking: "-.015em",
  container: 1240,
  rhythm: { tight: [40, 28], normal: [88, 64], airy: [128, 88] },
  radius: { sm: "12px", md: "18px", lg: "28px", btn: "12px", arch: "28px" },
  line: { alpha: 0.09, width: 1 },
  elevation: { float: "0 16px 32px -16px rgb(13 23 38 / .3)", card: "0 1px 0 rgb(13 23 38 / .04), 0 24px 48px -24px rgb(13 23 38 / .28)" },
  neutrals: {
    dark: false, hueBias: 250, chroma: 0.008,
    bg: "#ffffff", surface: "#ffffff", sunken: "#f4f6f9", ink: "#0d1726", ink2: "#3b4658", muted: "#5f697b", line: "#e4e8ee",
    band: "#0d1726", bandInk: "#ffffff",
  },
  brand: { default: "#1747c9", accent: "#0f348f", fit: { l: [0.38, 0.52], c: [0.06, 0.2] }, button: "brand" },
  image: {
    grade: "none",
    portrait: "none",
    overlay: "linear-gradient(0deg,rgb(13 23 38/.6),transparent 50%)",
    grain: 0,
    mask: "round",
    ratios: { hero: "16:10", side: "3:2", doctor: "1:1" },
  },
  plates: { default: "grid", hero: "rings", doctor: "mono" },
  icons: "regular",
  motion: { rise: 12, dur: 400, stagger: 60, heroScale: false },
  buttons: "soft-rect",
  compose: {
    eyebrow: "label",
    header: "split",
    services: "bento",
    doctors: "row",
    hero: "hero_booking",
    phoneBar: "bar",
    notes: "Utility bar over the header; hero = H1 + checks + insurers at the start and the booking card on a rings plate at the end with a rating chip overlapping; services as bento with one dark feature tile; doctors as horizontal cards (monogram, meta row, next slot, book); brand fills the primary button.",
  },
  vars: { "--fs-pf": "26px", "--fs-stat": "clamp(36px,3.6vw,52px)", "--ghost": "rgb(13 23 38/.05)", "--rule-strong": "var(--line)", "--fw-brand": "600", "--fs-brand": "20px", "--fs-nav": "15px", "--hd-h": "72px" },
  css: `
.th-clinical .eb{color:var(--brand-text)}
.th-clinical .eb.num .n{display:none}
.th-clinical .brand .mk{display:grid}
.th-clinical .sv-row h3{font-size:19px}
.th-clinical .badge2.tn-success{padding-inline:.85rem}
.th-clinical .dr-row .av .pl-mono{background:var(--brand);--plate-letter:var(--brand-ink)}
.th-clinical .dr-row .av .ltr-big{font-size:1.6rem;transform:none}
.th-clinical .chips2 li{border-radius:8px;background:var(--surface);font-family:var(--f-head);font-weight:500;color:var(--muted)}
.th-clinical .fm{border-radius:20px}
.th-clinical .ledger .sv-list{border-top:2px solid var(--ink);border-bottom:2px solid var(--ink)}
.th-clinical .ledger .sv-list li:nth-child(even){background:color-mix(in srgb,var(--brand) 5%,transparent)}
.th-clinical .ledger .sv-row{padding-inline:.9rem;padding-block:1.15rem}
.th-clinical .ledger .sv-row .n{align-self:stretch;display:grid;place-items:center;border-inline-end:1px solid var(--line);font:600 .95rem/1 var(--f-num);color:var(--brand-text);font-variant-numeric:tabular-nums}
.th-clinical .ledger .sv-row .price b{font-variant-numeric:tabular-nums}
.th-clinical .ledger .sv-row h3{font-size:18px}
`,
};
