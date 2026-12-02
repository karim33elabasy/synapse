// Platform sample pictures (src/samples.ts): abstract, neutral illustrations drawn here as SVG (no photos, no people,
// no brands) and rendered to WebP by Chromium + Pillow into samples/out/<name>.webp. Upload each to R2
// `synapse-sites/platform/samples/<name>.webp` (platform files, not in any clinic's quota); the Worker serves them at
// `/_lib/samples/<name>.webp`.
//   PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node samples/build.mjs
import { execFileSync } from "node:child_process";
import { mkdirSync, rmSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { chromium } from "/opt/node-tools/node_modules/playwright/index.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const OUT = join(here, "out");
const SRC = join(here, "svg");
mkdirSync(OUT, { recursive: true });
mkdirSync(SRC, { recursive: true });

// Neutral sample palette: warm paper, misty blue, sage, slate ink and one soft peach.
const C = { paper: "#f7f4ee", mist: "#e3ecf2", mist2: "#cddbe5", sage: "#d5e3dc", sage2: "#a9c4b8", ink: "#3b4a5a", ink2: "#64748b", peach: "#f3cfb3", peach2: "#e9a97f", white: "#ffffff", sky: "#eaf3f8" };
const S = `fill="none" stroke="${C.ink}" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"`;
const s = (w = 5, c = C.ink) => `fill="none" stroke="${c}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round"`;
const svg = (w, h, body, defs = "") => `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}"><defs>${defs}</defs>${body}</svg>`;
const lg = (id, a, b, x2 = 0, y2 = 1) => `<linearGradient id="${id}" x1="0" y1="0" x2="${x2}" y2="${y2}"><stop offset="0" stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient>`;
const rg = (id, a, b) => `<radialGradient id="${id}"><stop offset="0" stop-color="${a}"/><stop offset="1" stop-color="${b}" stop-opacity="0"/></radialGradient>`;
const plant = (x, y, k = 1) => `<g transform="translate(${x} ${y}) scale(${k})">
  <path d="M-42 0 h84 l-10 86 h-64 z" fill="${C.peach}" ${s(5)}/>
  <path d="M0 0 C-8 -70 -60 -90 -88 -96 C-70 -60 -40 -30 0 0" fill="${C.sage}" ${s(5)}/>
  <path d="M0 0 C10 -90 50 -130 86 -140 C80 -90 50 -40 0 0" fill="${C.sage2}" ${s(5)}/>
  <path d="M0 0 C-4 -60 4 -130 -10 -180 C20 -140 26 -70 0 0" fill="${C.sage}" ${s(5)}/></g>`;
const sparkle = (x, y, r, c = C.white) => `<path d="M${x} ${y - r} Q${x} ${y} ${x + r} ${y} Q${x} ${y} ${x} ${y + r} Q${x} ${y} ${x - r} ${y} Q${x} ${y} ${x} ${y - r} z" fill="${c}"/>`;
const tooth = (x, y, k, fill, face = true) => `<g transform="translate(${x} ${y}) scale(${k})">
  <path d="M-120 -110 C-170 -110 -190 -50 -175 10 C-160 70 -140 120 -120 190 C-110 230 -70 235 -60 190 C-50 140 -40 100 0 100 C40 100 50 140 60 190 C70 235 110 230 120 190 C140 120 160 70 175 10 C190 -50 170 -110 120 -110 C70 -110 40 -85 0 -85 C-40 -85 -70 -110 -120 -110 z" fill="${fill}" ${s(9)}/>
  ${face ? `<circle cx="-55" cy="-5" r="13" fill="${C.ink}"/><circle cx="55" cy="-5" r="13" fill="${C.ink}"/><path d="M-50 45 Q0 90 50 45" ${s(9)}/><circle cx="-95" cy="35" r="16" fill="${C.peach}" opacity=".8"/><circle cx="95" cy="35" r="16" fill="${C.peach}" opacity=".8"/>` : ""}</g>`;

const SVGS = {
  clinic_room: () => svg(1600, 1000, `
    <rect width="1600" height="1000" fill="url(#wall)"/><rect y="720" width="1600" height="280" fill="${C.sage}"/>
    <path d="M0 720 H1600" ${s(4, C.sage2)}/>
    <rect x="980" y="150" width="440" height="380" rx="28" fill="url(#sky)" ${S}/><path d="M1200 150 V530 M980 340 H1420" ${S}/>
    <circle cx="1330" cy="245" r="42" fill="${C.peach}" opacity=".9"/>
    <path d="M1010 470 Q1080 420 1150 470 T1290 470 T1400 460" ${s(4, C.sage2)}/>
    <rect x="250" y="170" width="200" height="150" rx="18" fill="${C.white}" ${S}/><path d="M350 205 V285 M310 245 H390" ${s(14, C.sage2)}/>
    <circle cx="640" cy="230" r="62" fill="${C.white}" ${S}/><path d="M640 230 V190 M640 230 L668 248" ${S}/>
    <ellipse cx="560" cy="880" rx="430" ry="34" fill="${C.sage2}" opacity=".5"/>
    <rect x="180" y="560" width="780" height="70" rx="35" fill="${C.white}" ${S}/>
    <rect x="200" y="520" width="190" height="50" rx="25" fill="${C.mist}" ${S}/>
    <path d="M260 630 L230 860 M880 630 L910 860 M300 760 H860" ${S}/>
    <rect x="1060" y="600" width="260" height="250" rx="20" fill="${C.white}" ${S}/><path d="M1060 680 H1320 M1060 760 H1320 M1170 640 H1210 M1170 720 H1210 M1170 800 H1210" ${S}/>
    <path d="M1120 600 V470 Q1120 420 1170 420 H1250" ${S}/><path d="M1230 395 L1300 395 L1280 445 L1250 445 z" fill="${C.peach}" ${S}/>
    ${plant(1460, 770, 1.05)}`, lg("wall", C.sky, C.paper) + lg("sky", "#f4f9fc", C.mist2)),

  reception: () => svg(1200, 1500, `
    <rect width="1200" height="1500" fill="url(#w)"/><rect y="1140" width="1200" height="360" fill="${C.sage}"/>
    <path d="M300 0 V170 M600 0 V120 M900 0 V170" ${s(4)}/>
    <path d="M240 170 h120 l-25 60 h-70 z M540 120 h120 l-25 60 h-70 z M840 170 h120 l-25 60 h-70 z" fill="${C.peach}" ${S}/>
    <circle cx="600" cy="460" r="120" fill="${C.white}" ${S}/><path d="M600 405 V515 M545 460 H655" ${s(22, C.sage2)}/>
    <rect x="140" y="760" width="920" height="400" rx="40" fill="${C.white}" ${S}/><path d="M140 860 H1060" ${S}/>
    <rect x="260" y="640" width="260" height="170" rx="16" fill="${C.mist}" ${S}/><path d="M390 810 V860 M330 860 H450" ${S}/>
    <path d="M300 690 H470 M300 730 H420" ${s(6, C.ink2)}/>
    <rect x="700" y="690" width="160" height="70" rx="12" fill="${C.peach}" ${S}/>
    <path d="M220 960 H520 M220 1020 H420" ${s(5, C.mist2)}/>
    ${plant(1080, 1180, 1.1)}<ellipse cx="600" cy="1220" rx="520" ry="34" fill="${C.sage2}" opacity=".5"/>`, lg("w", C.sky, C.paper)),

  doctor: () => svg(1200, 1500, `
    <rect width="1200" height="1500" fill="url(#bg)"/><circle cx="600" cy="640" r="470" fill="url(#halo)"/>
    <path d="M190 1500 C210 1180 330 1010 600 1010 C870 1010 990 1180 1010 1500 z" fill="${C.white}" ${s(7)}/>
    <path d="M480 1030 L600 1260 L720 1030" fill="${C.mist}" ${s(7)}/><path d="M600 1260 V1500" ${s(7)}/>
    <path d="M530 1000 h140 v80 q-70 50 -140 0 z" fill="${C.peach}" ${s(7)}/>
    <ellipse cx="600" cy="760" rx="190" ry="225" fill="${C.peach}" ${s(7)}/>
    <path d="M415 720 C410 560 500 505 600 505 C700 505 790 560 785 720 C760 640 690 610 600 610 C510 610 440 640 415 720 z" fill="${C.ink}"/>
    <path d="M470 1050 C430 1180 470 1290 560 1300" ${s(9)}/><circle cx="566" cy="1302" r="26" fill="${C.mist2}" ${s(7)}/>
    <path d="M730 1050 C780 1150 770 1230 730 1260" ${s(9)}/>
    <rect x="760" y="1270" width="130" height="170" rx="14" fill="${C.sage}" ${s(7)}/><path d="M790 1320 H860 M790 1360 H860 M790 1400 H840" ${s(6)}/>
    <rect x="390" y="1180" width="70" height="16" rx="8" fill="${C.sage2}"/>`, lg("bg", C.mist, C.paper) + rg("halo", C.white, C.white)),

  smile: () => svg(1200, 1200, `
    <rect width="1200" height="1200" fill="url(#bg)"/>
    <path d="M190 620 C150 380 360 200 620 210 C900 220 1080 400 1030 650 C990 870 800 1010 580 990 C360 970 220 840 190 620 z" fill="${C.mist}"/>
    ${tooth(600, 560, 1.75, C.white)}
    ${sparkle(930, 300, 46, C.peach2)}${sparkle(1010, 420, 24, C.sage2)}${sparkle(260, 330, 34, C.sage2)}${sparkle(300, 900, 22, C.peach2)}`, lg("bg", C.paper, C.sky)),

  before: () => svg(1200, 900, `<rect width="1200" height="900" fill="url(#bg)"/>
    <ellipse cx="600" cy="800" rx="330" ry="30" fill="${C.ink2}" opacity=".15"/>${tooth(600, 430, 1.45, "#e8dcc0", false)}
    <circle cx="520" cy="430" r="22" fill="#cdb88c" opacity=".8"/><circle cx="690" cy="380" r="16" fill="#cdb88c" opacity=".8"/><circle cx="640" cy="520" r="12" fill="#cdb88c" opacity=".7"/>`,
    lg("bg", "#eceae6", "#dcd9d3")),
  after: () => svg(1200, 900, `<rect width="1200" height="900" fill="url(#bg)"/>
    <ellipse cx="600" cy="800" rx="330" ry="30" fill="${C.ink2}" opacity=".12"/>${tooth(600, 430, 1.45, C.white, false)}
    ${sparkle(840, 210, 40, C.white)}${sparkle(905, 300, 20, C.white)}${sparkle(330, 260, 26, C.white)}`, lg("bg", C.sky, C.mist2)),
  before_after: () => svg(1600, 900, `
    <rect width="800" height="900" fill="url(#b)"/><rect x="800" width="800" height="900" fill="url(#a)"/>
    ${tooth(400, 440, 1.3, "#e8dcc0", false)}<circle cx="340" cy="430" r="20" fill="#cdb88c" opacity=".8"/><circle cx="480" cy="380" r="14" fill="#cdb88c"/>
    ${tooth(1200, 440, 1.3, C.white, false)}${sparkle(1420, 220, 38)}${sparkle(1470, 300, 18)}
    <path d="M800 0 V900" stroke="${C.white}" stroke-width="8"/><circle cx="800" cy="450" r="54" fill="${C.white}" ${s(6)}/>
    <path d="M770 450 l-16 -16 M770 450 l-16 16 M754 450 H846 M830 450 l16 -16 M830 450 l16 16" ${s(6)}/>`, lg("b", "#eceae6", "#dcd9d3") + lg("a", C.sky, C.mist2)),

  video_poster: () => svg(1600, 900, `
    <rect width="1600" height="900" fill="url(#bg)"/><rect y="640" width="1600" height="260" fill="#244a52"/>
    <path d="M0 640 H1600" ${s(4, "#5b8a8f")}/>
    <rect x="1040" y="140" width="380" height="330" rx="24" fill="#3f6f74" ${s(5, "#8fb7b8")}/><path d="M1230 140 V470 M1040 305 H1420" ${s(5, "#8fb7b8")}/>
    <rect x="180" y="520" width="700" height="64" rx="32" fill="#e6efee" ${s(5, "#8fb7b8")}/><path d="M240 584 L210 790 M820 584 L850 790" ${s(6, "#8fb7b8")}/>
    <rect x="260" y="160" width="180" height="140" rx="16" fill="#3f6f74" ${s(5, "#8fb7b8")}/><path d="M350 190 V270 M310 230 H390" ${s(14, "#a9c9c6")}/>
    <ellipse cx="530" cy="820" rx="400" ry="30" fill="#163238" opacity=".6"/>
    <g opacity=".85" transform="translate(1460 640)"><path d="M-40 0 h80 l-10 86 h-60 z" fill="#c9926c" ${s(5, "#8fb7b8")}/><path d="M0 0 C10 -90 50 -130 86 -140 C80 -90 50 -40 0 0" fill="#6fa08f"/><path d="M0 0 C-8 -70 -60 -90 -88 -96 C-70 -60 -40 -30 0 0" fill="#86b3a3"/></g>`,
    lg("bg", "#2f5d63", "#1d3d45")),

  hero_wide: () => svg(1920, 1000, `
    <rect width="1920" height="1000" fill="url(#bg)"/>
    <path d="M0 760 C320 660 560 820 900 740 C1240 660 1500 560 1920 640 V1000 H0 z" fill="${C.mist2}" opacity=".8"/>
    <path d="M0 860 C360 780 700 900 1060 830 C1380 770 1640 720 1920 780 V1000 H0 z" fill="${C.sage}" opacity=".9"/>
    <g transform="translate(1340 210)" opacity=".9"><rect x="0" y="120" width="420" height="380" rx="20" fill="${C.white}" ${s(5)}/>
      <path d="M140 0 h140 v120 h-140 z" fill="${C.white}" ${s(5)}/><path d="M210 30 V90 M180 60 H240" ${s(16, C.sage2)}/>
      <path d="M40 180 h70 v70 h-70z M175 180 h70 v70 h-70z M310 180 h70 v70 h-70z M40 300 h70 v70 h-70z M310 300 h70 v70 h-70z" fill="${C.sky}" ${s(4)}/>
      <path d="M175 500 V330 h70 v170" fill="${C.peach}" ${s(5)}/></g>
    <circle cx="1240" cy="190" r="56" fill="${C.peach}" opacity=".7"/>
    ${plant(1830, 700, 0.9)}${plant(1250, 720, 0.75)}`, lg("bg", C.sky, C.paper, 1, 1)),

  kids: () => svg(1200, 1200, `
    <rect width="1200" height="1200" fill="url(#bg)"/>
    <path d="M300 420 C300 330 430 300 460 380 C470 300 600 290 620 380" ${s(5, C.ink2)} opacity=".0"/>
    <g><path d="M820 520 C880 640 840 760 850 980" ${s(4, C.ink2)}/><ellipse cx="820" cy="420" rx="110" ry="130" fill="${C.peach2}" ${S}/><path d="M808 548 l12 22 l12 -22z" fill="${C.peach2}" ${S}/></g>
    <g><path d="M960 470 C1000 600 960 760 990 980" ${s(4, C.ink2)}/><ellipse cx="960" cy="370" rx="90" ry="108" fill="${C.sage2}" ${S}/><path d="M950 476 l10 18 l10 -18z" fill="${C.sage2}" ${S}/></g>
    <g transform="translate(430 720)"><circle cx="-120" cy="-190" r="58" fill="#d9b48f" ${S}/><circle cx="120" cy="-190" r="58" fill="#d9b48f" ${S}/>
      <circle cx="0" cy="-60" r="190" fill="#e6c39f" ${S}/><ellipse cx="0" cy="10" rx="80" ry="62" fill="${C.paper}" ${S}/>
      <circle cx="-62" cy="-100" r="16" fill="${C.ink}"/><circle cx="62" cy="-100" r="16" fill="${C.ink}"/><ellipse cx="0" cy="-10" rx="22" ry="16" fill="${C.ink}"/><path d="M-30 30 Q0 55 30 30" ${S}/>
      <path d="M-170 120 C-170 330 170 330 170 120" fill="#e6c39f" ${S}/><circle cx="0" cy="200" r="40" fill="${C.mist}" ${S}/></g>
    <rect x="160" y="940" width="160" height="160" rx="20" fill="${C.mist2}" ${S}/><path d="M205 1060 l35 -80 l35 80 M218 1030 h44" ${S}/>
    <ellipse cx="560" cy="1110" rx="440" ry="30" fill="${C.ink2}" opacity=".12"/>
    ${sparkle(220, 240, 40, C.peach2)}${sparkle(640, 170, 28, C.sage2)}${sparkle(1080, 1050, 30, C.peach2)}`, lg("bg", "#fdf6ee", C.sky)),

  physio: () => svg(1200, 900, `
    <rect width="1200" height="900" fill="url(#bg)"/><rect y="660" width="1200" height="240" fill="${C.sage}"/>
    <rect x="120" y="640" width="620" height="44" rx="22" fill="${C.mist2}" ${S}/>
    <circle cx="880" cy="500" r="190" fill="${C.peach}" ${S}/><path d="M700 470 C780 420 980 420 1065 470 M720 580 C800 640 960 640 1050 580" ${s(5, C.peach2)}/>
    <g transform="translate(300 560)"><rect x="-150" y="-26" width="300" height="52" rx="10" fill="${C.ink2}"/><rect x="-200" y="-70" width="70" height="140" rx="18" fill="${C.ink}"/><rect x="130" y="-70" width="70" height="140" rx="18" fill="${C.ink}"/></g>
    <path d="M140 300 C260 180 380 420 520 300 S760 240 820 210" ${s(14, C.sage2)}/>
    <circle cx="140" cy="300" r="18" fill="${C.ink}"/><circle cx="820" cy="210" r="18" fill="${C.ink}"/>
    <ellipse cx="880" cy="700" rx="200" ry="22" fill="${C.ink2}" opacity=".15"/>`, lg("bg", C.sky, C.paper)),

  skin: () => svg(1200, 900, `
    <rect width="1200" height="900" fill="url(#bg)"/><circle cx="820" cy="380" r="320" fill="${C.white}" opacity=".55"/>
    <path d="M140 820 C180 600 330 470 520 430 C460 600 330 740 140 820 z" fill="${C.sage}" ${S}/><path d="M140 820 C260 690 380 560 520 430" ${s(4)}/>
    <path d="M300 860 C330 700 430 610 560 600 C520 720 430 800 300 860 z" fill="${C.sage2}" ${S}/>
    <rect x="610" y="470" width="300" height="230" rx="40" fill="${C.white}" ${S}/><rect x="590" y="410" width="340" height="80" rx="24" fill="${C.peach}" ${S}/>
    <path d="M660 580 H860" ${s(5, C.mist2)}/>
    <rect x="980" y="380" width="110" height="320" rx="30" fill="${C.mist}" ${S}/><rect x="1005" y="290" width="60" height="96" rx="12" fill="${C.ink2}" ${S}/><circle cx="1035" cy="268" r="30" fill="${C.peach2}" ${S}/>
    <path d="M760 200 C760 200 720 250 720 280 a40 40 0 0 0 80 0 C800 250 760 200 760 200 z" fill="${C.mist2}" ${S}/>
    <path d="M880 150 C880 150 856 182 856 200 a24 24 0 0 0 48 0 C904 182 880 150 880 150 z" fill="${C.mist2}" ${S}/>
    <ellipse cx="840" cy="730" rx="300" ry="24" fill="${C.ink2}" opacity=".14"/>`, lg("bg", "#fbf3ec", C.sky, 1, 1)),

  certificate: () => svg(1200, 900, `
    <rect width="1200" height="900" fill="url(#bg)"/>
    <rect x="150" y="110" width="900" height="640" rx="26" fill="${C.white}" ${S}/><rect x="190" y="150" width="820" height="560" rx="14" ${s(3, C.mist2)}/>
    <path d="M430 250 H770" ${s(14, C.ink2)}/><path d="M360 330 H840 M400 390 H800 M450 450 H750" ${s(7, C.mist2)}/>
    <path d="M260 620 H460 M740 620 H940" ${s(4, C.ink2)}/>
    <g transform="translate(600 600)"><path d="M-50 40 L-80 170 L-30 140 L0 180 L0 60 M50 40 L80 170 L30 140 L0 180" fill="${C.peach2}" ${S}/>
    <circle r="82" fill="${C.peach}" ${S}/><circle r="54" ${s(4)}/>${sparkle(0, 0, 30, C.white)}</g>
    <ellipse cx="600" cy="800" rx="460" ry="26" fill="${C.ink2}" opacity=".14"/>`, lg("bg", C.mist, C.paper)),
};

// Generic insurer placeholders: a rounded wordmark «شركة تأمين ١…٦» with a simple abstract mark (no real brand).
const DIG = ["١", "٢", "٣", "٤", "٥", "٦"];
const MARKS = [
  (c) => `<circle cx="0" cy="0" r="30" fill="${c}"/><circle cx="0" cy="0" r="13" fill="#fff"/>`,
  (c) => `<path d="M0 -34 L30 -22 V6 C30 24 14 34 0 40 C-14 34 -30 24 -30 6 V-22 z" fill="${c}"/><path d="M-12 2 l9 9 l16 -18" fill="none" stroke="#fff" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>`,
  (c) => `<path d="M0 -34 L30 -17 V17 L0 34 L-30 17 V-17 z" fill="${c}"/>`,
  (c) => `<path d="M-28 28 C-28 -10 0 -34 30 -34 C30 4 4 28 -28 28 z" fill="${c}"/>`,
  (c) => `<rect x="-30" y="-30" width="60" height="60" rx="16" fill="${c}"/><path d="M0 -14 V14 M-14 0 H14" stroke="#fff" stroke-width="7" stroke-linecap="round"/>`,
  (c) => `<circle cx="-11" cy="0" r="22" fill="${c}" opacity=".7"/><circle cx="11" cy="0" r="22" fill="${c}"/>`,
];
const INK = ["#3f5566", "#4b5d52", "#5a4f66", "#5b5145", "#3f5c63", "#4c4f5c"];
for (let i = 0; i < 6; i++) {
  SVGS[`insurer_${i + 1}`] = () => svg(480, 192, `
    <rect x="6" y="16" width="468" height="160" rx="80" fill="#fff" stroke="#dfe5ea" stroke-width="3"/>
    <g transform="translate(410 96)">${MARKS[i](INK[i])}</g>
    <text x="362" y="112" text-anchor="start" font-family="Cairo" font-weight="700" font-size="46" fill="${INK[i]}" direction="rtl">شركة تأمين ${DIG[i]}</text>`);
}

const font = join(here, "../fonts/cairo-arabic-700-normal.woff2");
const browser = await chromium.launch();
const page = await browser.newPage({ deviceScaleFactor: 1 });
for (const [name, make] of Object.entries(SVGS)) {
  const code = make();
  writeFileSync(join(SRC, `${name}.svg`), code + "\n");
  const [, w, h] = /width="(\d+)" height="(\d+)"/.exec(code).map(Number);
  await page.setViewportSize({ width: w, height: h });
  const tmp = join(OUT, "_render.html");
  writeFileSync(tmp, `<!doctype html><html><head><meta charset="utf-8"><style>@font-face{font-family:Cairo;font-weight:700;src:url("file://${font}")}html,body{margin:0;background:transparent}svg{display:block}</style></head><body>${code}</body></html>`);
  await page.goto("file://" + tmp);
  await page.evaluate(() => document.fonts.ready);
  const png = join(OUT, `${name}.png`);
  await page.screenshot({ path: png, omitBackground: name.startsWith("insurer_") });
  execFileSync("python3", ["-I", "-c", "import sys\nfrom PIL import Image\nim=Image.open(sys.argv[1])\nim=im if im.mode=='RGBA' and sys.argv[3]=='1' else im.convert('RGB')\nim.save(sys.argv[2],'WEBP',quality=82,method=6)\nimport os\nos.remove(sys.argv[1])", png, join(OUT, `${name}.webp`), name.startsWith("insurer_") ? "1" : "0"]);
  console.log("sample", name, w, h);
}
await browser.close();
rmSync(join(OUT, "_render.html"), { force: true });
