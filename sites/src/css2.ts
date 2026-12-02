// Site stylesheet of builder v2 (spec 025): design tokens from the theme (colours, fonts, corners, buttons) as CSS
// variables, the self-hosted fonts in use, the v1 widget styles (widgets keep the v1 markup inside), and the v2 layer:
// sections, rows, columns, elements, the fixed extra classes and the entrance animations. Light only (explicit
// backgrounds and colours are the owner's choice; a dark theme is a later option, spec 025 Phase D).

import type { ResolvedTheme } from "./theme.ts";
import { WEB_FONTS } from "./catalog.ts";
import { tonalScale } from "./theme.ts";
import { BASE_CSS, STYLE_CSS, minifyCss } from "./css.ts";

const V2 = `
html{color-scheme:light}
h1,h2,h3,h4{color:var(--hc,inherit)}
.sc{position:relative;padding-block:clamp(2.75rem,6.5vw,5.5rem);background-repeat:no-repeat}
.sc>.in{position:relative;z-index:1;width:min(100% - 2.5rem,var(--maxw,72rem));margin-inline:auto}
.sc.wide>.in{--maxw:90rem}
.sc.full>.in{width:100%;padding-inline:clamp(1rem,3vw,2.5rem)}
.sc>.in>.rw+.rw{margin-top:var(--rg,clamp(1.5rem,3vw,2.5rem))}
.sc.sticky{position:sticky;top:0;z-index:25}
.tone-dark{--fg:#fff;--hc:#fff;--muted:rgba(255,255,255,.84);--line:rgba(255,255,255,.22);--soft:rgba(255,255,255,.12);--card:rgba(255,255,255,.08);color:#fff}
.tone-dark a:not(.btn){color:#fff}
.tone-dark .btn-o{color:#fff;border-color:rgba(255,255,255,.8)}
.tone-dark .badge2.tn-soft{background:rgba(255,255,255,.16);color:#fff}
.rw{display:grid;gap:var(--gap,clamp(1.25rem,3vw,2.5rem));grid-template-columns:minmax(0,1fr)}
.l-1-1{grid-template-columns:repeat(2,minmax(0,1fr))}
.l-1-1-1{grid-template-columns:repeat(3,minmax(0,1fr))}
.l-1-1-1-1{grid-template-columns:repeat(4,minmax(0,1fr))}
.l-2-1{grid-template-columns:minmax(0,2fr) minmax(0,1fr)}
.l-1-2{grid-template-columns:minmax(0,1fr) minmax(0,2fr)}
.l-3-1{grid-template-columns:minmax(0,3fr) minmax(0,1fr)}
.l-1-3{grid-template-columns:minmax(0,1fr) minmax(0,3fr)}
.l-1-2-1{grid-template-columns:minmax(0,1fr) minmax(0,2fr) minmax(0,1fr)}
@media (max-width:1023.98px){.l-1-1-1,.l-1-1-1-1{grid-template-columns:repeat(2,minmax(0,1fr))}.l-1-2-1{grid-template-columns:minmax(0,1fr)}}
@media (max-width:639.98px){.rw{grid-template-columns:minmax(0,1fr)}}
.cl{display:flex;flex-direction:column;gap:var(--gap,1rem);min-width:0;align-items:stretch}
.cl>*{margin-block:0}
.cl>.e-buttons,.cl>.e-button{margin-top:.35rem}
.e-heading{margin:0;overflow-wrap:anywhere;text-wrap:balance}
h1.e-heading{font-size:${"var(--h1fs,clamp(2.05rem,1.4rem + 3vw,3.4rem))"};line-height:1.15}
html:lang(ar) h1.e-heading{line-height:1.35}
h2.e-heading{font-size:clamp(1.7rem,1.3rem + 1.8vw,2.5rem)}
h3.e-heading{font-size:clamp(1.2rem,1.1rem + .5vw,1.45rem)}
h4.e-heading{font-size:1.1rem}
.e-text{overflow-wrap:anywhere}
.e-text p{margin:0 0 .9em}.e-text p:last-child{margin:0}
.e-text ul,.e-text ol{margin:0 0 .9em;padding-inline-start:1.3em}
.e-text li+li{margin-top:.3em}
.tc-primary{color:var(--p)}.tc-accent{color:var(--a)}.tc-muted{color:var(--muted)}.tc-text{color:var(--fg)}.tc-white{color:#fff}
.e-image{margin:0}
.e-image img{display:block;width:100%;height:auto;border-radius:inherit}
.e-image figcaption{margin-top:.5rem;color:var(--muted);font-size:.9rem}
.e-buttons{display:flex;flex-wrap:wrap;gap:.75rem;justify-content:var(--jc,flex-start)}
.e-button{display:flex;justify-content:var(--jc,flex-start)}
.e-button .btn-block{flex:1}
.btn-s{background:var(--a);color:var(--ona)}
.btn-p:hover{background:var(--p-hover);filter:none}.btn-p:active{background:var(--p-pressed)}
.btn-g{background:var(--soft);color:var(--p)}
.btn-w{background:#fff;color:var(--p)}
.btn-l{padding-inline:0;min-height:auto;background:none;color:var(--p);text-decoration:underline;text-underline-offset:.25em}
.bs-soft .btn-p{background:color-mix(in srgb,var(--p) 14%,#fff);color:var(--p)}
.bs-outline .btn-p{background:transparent;border-color:var(--p);color:var(--p)}
.tone-dark .btn-w,.tone-dark .btn-p{box-shadow:0 10px 24px -14px rgba(0,0,0,.6)}
.e-icon{display:flex;justify-content:var(--jc,flex-start)}
.e-icon .ib{display:grid;place-items:center;width:calc(var(--isz,40px) * 1.75);height:calc(var(--isz,40px) * 1.75);color:var(--p)}
.e-icon .ib.sh-circle{border-radius:50%;background:var(--soft)}
.e-icon .ib.sh-square{border-radius:var(--r2);background:var(--soft)}
.e-icon .ic{width:var(--isz,40px);height:var(--isz,40px)}
.e-divider{border:0;margin-inline:var(--mi,0 auto);height:0}
.e-list{list-style:none;margin:0;padding:0;display:grid;gap:.6rem}
.e-list li{display:flex;gap:.6rem;align-items:flex-start}
.e-list .ic{flex:none;margin-top:.2em;color:var(--p)}
.e-list.ol{counter-reset:n}
.e-list.ol li::before{counter-increment:n;content:counter(n);display:grid;place-items:center;flex:none;width:1.75rem;height:1.75rem;border-radius:50%;background:var(--soft);color:var(--p);font-weight:700;font-size:.9rem}
.e-quote{margin:0;padding:1.25rem 1.5rem;border-inline-start:4px solid var(--p);background:var(--soft);border-radius:var(--r2)}
.e-quote blockquote{margin:0;font-size:1.12em}
.e-quote figcaption{margin-top:.6rem;color:var(--muted);font-weight:650}
.e-counter{display:flex;flex-direction:column;align-items:var(--ai,flex-start)}
.e-counter b{font-size:clamp(2rem,1.5rem + 2vw,3rem);line-height:1.1;color:var(--p);font-variant-numeric:tabular-nums}
.tone-dark .e-counter b{color:#fff}
.e-counter>span{color:var(--muted)}
.e-countdown{display:flex;flex-direction:column;align-items:var(--ai,flex-start);gap:.5rem}
.cd{display:flex;gap:.5rem;direction:ltr}
.cd span{display:grid;min-width:4rem;padding:.6rem .5rem;border-radius:var(--r2);background:var(--card);border:1px solid var(--line);text-align:center;font-size:.8rem;color:var(--muted)}
.cd b{display:block;font-size:1.6rem;line-height:1.1;color:var(--fg);font-variant-numeric:tabular-nums}
.cd-end{font-weight:650}
.emb{position:relative;width:100%;aspect-ratio:16/9;border-radius:var(--r2);overflow:hidden;background:#0b1220}
.emb.r-4-3{aspect-ratio:4/3}.emb.r-1-1{aspect-ratio:1/1}.emb.r-9-16{aspect-ratio:9/16;max-width:24rem}
.emb.map{aspect-ratio:auto;height:var(--mh,360px);background:var(--soft)}
.emb iframe{position:absolute;inset:0;width:100%;height:100%;border:0}
.emb-f{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:.75rem;color:#fff;text-decoration:none;text-align:center;padding:1rem}
.emb.map .emb-f{color:var(--fg)}
.emb-f img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;opacity:.7}
.emb-play{position:relative;display:grid;place-items:center;width:4.25rem;height:4.25rem;border-radius:50%;background:var(--p);color:var(--onp);box-shadow:0 12px 30px -10px rgba(0,0,0,.6)}
.emb-play .ic{width:1.8rem;height:1.8rem}
.emb-t{position:relative;font-weight:650;max-width:30ch}
.e-social{display:flex;flex-wrap:wrap;gap:.5rem;justify-content:var(--jc,flex-start)}
.e-social a{display:grid;place-items:center;width:2.6rem;height:2.6rem;border-radius:50%;background:var(--soft);color:var(--p)}
.e-social.sq a{border-radius:var(--r1)}.e-social.pl a{background:none}
.e-accordion{display:grid;gap:.6rem}
.e-tabs .tl{display:flex;flex-wrap:wrap;gap:.4rem;margin-bottom:1rem;border-bottom:1px solid var(--line)}
.e-tabs .tl button{padding:.6rem 1rem;border:0;border-bottom:3px solid transparent;background:none;font:inherit;font-weight:650;color:var(--muted);cursor:pointer}
.e-tabs .tl button[aria-selected=true]{color:var(--p);border-color:var(--p)}
.e-tabs .tl{display:none}.js .e-tabs .tl{display:flex}
.e-tabs .tp h3{font-size:1.1rem}.js .e-tabs .tp h3{display:none}
.e-tabs .tp+.tp{margin-top:1.25rem}.js .e-tabs .tp+.tp{margin-top:0}
.e-card{display:flex;flex-direction:column;height:100%;background:var(--card);border:1px solid var(--line);border-radius:var(--r2);overflow:hidden}
.e-card>img{display:block;width:100%;aspect-ratio:16/10;object-fit:cover}
.e-card .cb{display:flex;flex-direction:column;gap:.5rem;padding:1.25rem;flex:1}
.e-card h3{margin:0;font-size:1.15rem}
.e-card .ib{display:grid;place-items:center;width:3rem;height:3rem;border-radius:var(--r2);background:var(--soft);color:var(--p)}
.e-card .more{margin-top:auto}
.e-logos{display:flex;flex-wrap:wrap;align-items:center;justify-content:var(--jc,center);gap:1.5rem 2.5rem;margin:0;padding:0;list-style:none}
.e-logos img{display:block;height:2.75rem;width:auto;max-width:9rem;object-fit:contain}
.e-logos.gray img{filter:grayscale(1);opacity:.75}
.badge2{display:inline-flex;align-items:center;gap:.4rem;align-self:var(--ai,flex-start);padding:.3rem .85rem;border-radius:999px;font-weight:700;font-size:.9rem}
.tn-soft{background:var(--soft);color:var(--p)}.tn-primary{background:var(--p);color:var(--onp)}.tn-accent{background:var(--a);color:#fff}
.tn-dark{background:#0f172a;color:#fff}.tn-light{background:#fff;color:#0f172a}.tn-success{background:#dcfce7;color:#166534}
.e-menu{display:flex;flex-wrap:wrap;gap:.5rem 1.25rem;justify-content:var(--jc,flex-start)}
.e-menu.col{flex-direction:column}
.e-menu a{color:inherit;text-decoration:none;font-weight:600}
.e-gallery .gal{--cd:3;--ct:2;--cm:2}
.e-slides{position:relative}
.e-slides .ss{display:flex;overflow-x:auto;scroll-snap-type:x mandatory;gap:0;border-radius:var(--r2);scrollbar-width:none}
.e-slides .ss::-webkit-scrollbar{display:none}
.e-slides figure{flex:0 0 100%;margin:0;scroll-snap-align:start;position:relative}
.e-slides img{display:block;width:100%;aspect-ratio:var(--sr,16/9);object-fit:cover}
.e-slides figcaption{position:absolute;inset-inline:0;bottom:0;padding:1rem 1.25rem;background:linear-gradient(0deg,rgba(0,0,0,.6),transparent);color:#fff}
.e-slides .dots{display:flex;justify-content:center;gap:.4rem;margin-top:.75rem}
.e-slides .dots a{width:.6rem;height:.6rem;border-radius:50%;background:var(--line)}
.e-logo{display:flex;justify-content:var(--jc,flex-start)}
.e-logo a,.e-logo>span{display:inline-flex;align-items:center;gap:.6rem;color:inherit;text-decoration:none;font-weight:750;font-size:1.1rem}
.e-logo img,.e-logo .mono{width:var(--lsz,48px);height:var(--lsz,48px)}
.w{--cm:1;--ct:2;--cd:3;min-width:0}
.w>.wrap,.w .wrap{width:auto;margin-inline:0}
.w-doctors{--cd:4}.w-hours{--cd:2}
.w .head{margin-inline:var(--mi,0)}
.w-offer .offer{margin:0}
.w-whatsapp .band,.w-contact .band{margin:0}
.stats2{display:grid;grid-template-columns:repeat(auto-fit,minmax(7rem,1fr));gap:.75rem;margin:0;padding:0;list-style:none;text-align:center}
.stats2 li{padding:1.1rem .5rem;border-radius:var(--r2);background:var(--soft)}
.stats2 b{display:block;font-size:clamp(1.8rem,1.4rem + 1.5vw,2.5rem);line-height:1.1;color:var(--p);font-variant-numeric:tabular-nums}
.stats2 li>span{color:var(--muted);font-size:.92rem}
.tone-dark .stats2 li{background:rgba(255,255,255,.12)}.tone-dark .stats2 b{color:#fff}
.st-card{padding:1.5rem;background:var(--card);border:1px solid var(--line);border-radius:calc(var(--r2) * 1.4);box-shadow:0 24px 48px -28px rgba(2,6,23,.35)}
.tone-dark .st-card{background:rgba(255,255,255,.1);border-color:rgba(255,255,255,.25);box-shadow:none}
.st-card .st-logo{display:block;margin:0 auto 1rem;width:96px;height:96px;object-fit:contain}
.chips2{display:flex;flex-wrap:wrap;gap:.6rem;margin:0;padding:0;list-style:none;justify-content:var(--jc,flex-start)}
.chips2 li{display:inline-flex;align-items:center;gap:.5rem;padding:.55rem 1rem;border-radius:999px;background:var(--soft);color:var(--p);font-weight:650}
.doc1{display:flex;flex-direction:column;align-items:center;gap:.6rem;padding:1.75rem 1.25rem;text-align:center;background:var(--card);border:1px solid var(--line);border-radius:var(--r2)}
.doc1 .av{width:5rem;height:5rem;font-size:2rem}
.doc1 h3{margin:0;font-size:1.15rem}.doc1 p{margin:0;color:var(--muted)}
.br2{display:grid;gap:1.25rem}
.br2 .branch{display:grid;gap:1rem}
@media (min-width:1024px){.br2 .branch.has-map{grid-template-columns:minmax(0,1fr) minmax(0,1.2fr);align-items:start}}
.ins{display:grid;grid-template-columns:repeat(auto-fill,minmax(9rem,1fr));gap:.75rem;margin:0;padding:0;list-style:none}
.ins li{display:flex;flex-direction:column;align-items:center;justify-content:center;gap:.5rem;min-height:5.5rem;padding:.75rem;border:1px solid var(--line);border-radius:var(--r2);background:var(--card);text-align:center;font-weight:600}
.ins img{max-height:2.5rem;width:auto;object-fit:contain}
.qr2{display:inline-flex;flex-direction:column;align-items:center;gap:.5rem;padding:1rem;border-radius:var(--r2);background:#fff;border:1px solid var(--line);color:#0f172a;text-decoration:none}
.qr2 img{width:var(--qsz,160px);height:var(--qsz,160px)}
.langs2{display:flex;gap:.4rem;flex-wrap:wrap;justify-content:var(--jc,flex-start)}
.langs2 a{padding:.35rem .8rem;border:1px solid var(--line);border-radius:999px;color:inherit;text-decoration:none;font-weight:600}
.sc-hdr,.sc-ftr{padding-block:0}
.sc-hdr>.in,.sc-ftr>.in{width:100%}
.sc-hdr .rw,.sc-ftr .rw{display:block}
.w-header .wrap,.w-footer .wrap{width:min(100% - 2.5rem,var(--wrap));margin-inline:auto}
.sc-hdr .top{position:static}
.sc-hdr.sticky .top{position:static}
.foot .soc{display:flex;gap:.5rem;margin-top:.75rem}
.foot .soc a{display:grid;place-items:center;width:2.25rem;height:2.25rem;border-radius:50%;background:rgba(255,255,255,.1);color:#fff}
.foot .fh{margin-top:.75rem;font-size:.9rem}
.e-code iframe{display:block;width:100%;height:160px;border:0;background:transparent}
.credit{padding:.9rem 1rem;text-align:center;background:#0b1220;border-top:1px solid rgba(255,255,255,.08)}
.credit a{color:#94a3b8;font-size:.82rem;text-decoration:none;letter-spacing:.01em}
.credit a:hover{color:#e2e8f0;text-decoration:underline}
.credit.light{background:transparent;border-top:1px solid var(--line)}
.credit.light a{color:var(--muted)}
.lift{transition:transform .2s,box-shadow .2s}.lift:hover{transform:translateY(-4px);box-shadow:0 22px 44px -20px rgba(15,23,42,.35)}
.glass{background:rgba(255,255,255,.14);-webkit-backdrop-filter:blur(12px);backdrop-filter:blur(12px);border:1px solid rgba(255,255,255,.3)}
.pill{border-radius:999px}
.dots,.grid,.glow,.split{position:relative;isolation:isolate}
.dots::after,.grid::after,.glow::after,.split::after{content:"";position:absolute;inset:0;z-index:-1;pointer-events:none;border-radius:inherit}
.dots::after{background-image:radial-gradient(color-mix(in srgb,var(--p) 22%,transparent) 1.3px,transparent 1.7px);background-size:22px 22px;-webkit-mask-image:linear-gradient(160deg,#000 20%,transparent 85%);mask-image:linear-gradient(160deg,#000 20%,transparent 85%)}
.grid::after{background-image:linear-gradient(color-mix(in srgb,var(--p) 9%,transparent) 1px,transparent 1px),linear-gradient(90deg,color-mix(in srgb,var(--p) 9%,transparent) 1px,transparent 1px);background-size:48px 48px;-webkit-mask-image:radial-gradient(ellipse at 50% 0,#000 30%,transparent 80%);mask-image:radial-gradient(ellipse at 50% 0,#000 30%,transparent 80%)}
.glow::after{background:radial-gradient(42rem 26rem at 88% 0,color-mix(in srgb,var(--p) 24%,transparent),transparent 70%),radial-gradient(34rem 24rem at 0 100%,color-mix(in srgb,var(--a) 20%,transparent),transparent 70%)}
.split::after{inset-inline-start:auto;width:38%;background:var(--p)}
@media (max-width:639.98px){.split::after{inset-inline-start:0;width:auto;top:auto;height:34%}}
.raised{box-shadow:0 24px 48px -28px rgba(15,23,42,.38),0 2px 6px -2px rgba(15,23,42,.08)}
.raised.e-card,.raised .e-card{border-color:transparent;box-shadow:0 24px 48px -28px rgba(15,23,42,.38),0 2px 6px -2px rgba(15,23,42,.08)}
.flat.e-card,.flat .e-card{background:none;border:0;border-radius:0}.flat.e-card .cb,.flat .e-card .cb{padding:.25rem 0}
.balance{text-wrap:balance}
.carousel .grid{grid-template-columns:none;grid-auto-flow:column;grid-auto-columns:minmax(15rem,calc((100% - 3 * 1.25rem) / 4));overflow-x:auto;scroll-snap-type:x mandatory;padding-block-end:.75rem;scrollbar-width:thin}.carousel .grid>li{scroll-snap-align:start}
@media (max-width:1023.98px){.carousel .grid{grid-auto-columns:minmax(15rem,46%)}}@media (max-width:639.98px){.carousel .grid{grid-auto-columns:82%}}
.nowrap{white-space:nowrap}
.muted-links a{color:var(--muted)}
.underline-links a{text-decoration:underline}
.uppercase{text-transform:uppercase;letter-spacing:.06em}
@media (prefers-reduced-motion:no-preference){
.js .an:not(.in){opacity:0}
.js .an.in{animation:an-fade .7s cubic-bezier(.2,.7,.2,1) both}
.js .an-fade-up.in{animation-name:an-up}
.js .an-fade-start.in{animation-name:an-start}
.js .an-zoom.in{animation-name:an-zoom}
@keyframes an-fade{from{opacity:0}to{opacity:1}}
@keyframes an-up{from{opacity:0;transform:translateY(24px)}to{opacity:1;transform:none}}
@keyframes an-start{from{opacity:0;transform:translateX(-24px)}to{opacity:1;transform:none}}
[dir=rtl] .js .an-fade-start.in,.js[dir=rtl] .an-fade-start.in{animation-name:an-start-rtl}
@keyframes an-start-rtl{from{opacity:0;transform:translateX(24px)}to{opacity:1;transform:none}}
@keyframes an-zoom{from{opacity:0;transform:scale(.94)}to{opacity:1;transform:none}}
}
`;

/** `@font-face` rules of the self-hosted fonts a theme uses (Arabic and Latin subsets, `font-display: swap`). */
export function fontFaces(keys: string[]): string {
  let out = "";
  for (const k of keys) {
    const f = WEB_FONTS[k];
    if (!f) continue;
    for (const x of f.files) {
      const range = x.subset === "arabic"
        ? "U+0600-06FF,U+0750-077F,U+0870-088E,U+0890-0891,U+0898-08E1,U+08E3-08FF,U+200C-200E,U+2010-2011,U+204F,U+2E41,U+FB50-FDFF,U+FE70-FE74,U+FE76-FEFC"
        : "U+0000-00FF,U+0131,U+0152-0153,U+02BB-02BC,U+02C6,U+02DA,U+02DC,U+0304,U+0308,U+0329,U+2000-206F,U+2074,U+20AC,U+2122,U+2191,U+2193,U+2212,U+2215,U+FEFF,U+FFFD";
      out += `@font-face{font-family:"${f.family}";font-style:normal;font-weight:${x.w};font-display:swap;src:url("/_fonts/${x.file}") format("woff2");unicode-range:${range}}`;
    }
  }
  return out;
}

/** `assets/site.css` of a v2 site: tokens, fonts, widget (v1) styles, the v2 layer and the site header / footer rules. */
export function buildCss2(t: ResolvedTheme, chromeCss = ""): string {
  const p = t.palette, c = t.colors;
  const vars = `:root{--brand:${p.primary};--brand2:${p.accent};--p:${p.primary};--a:${p.accent};--onp:${t.onPrimary};` +
    `--bg:${c.bg};--fg:${c.text};--muted:${c.muted ?? `color-mix(in srgb,${c.text} 72%,${c.bg})`};--card:${c.surface};` +
    `--line:color-mix(in srgb,${c.text} 13%,${c.bg});--soft:${c.soft};` +
    // The page's own text colours, kept for light cards inside dark sections (style.ts inkFor).
    `--fg0:${c.text};--bg0:${c.bg};--card0:${c.surface};--muted0:${c.muted ?? `color-mix(in srgb,${c.text} 72%,${c.bg})`};--line0:color-mix(in srgb,${c.text} 13%,${c.bg});--soft0:${c.soft};` +
    `--ok:${c.success};--err:${c.danger};--ona:${t.onAccent};` +
    Object.entries(tonalScale(p.primary)).map(([k, v]) => `--p-${k}:${v};`).join("") +
    Object.entries(tonalScale(p.accent)).map(([k, v]) => `--a-${k}:${v};`).join("") +
    t.swatches.map((x) => `--sw-${x.name}:${x.hex};`).join("") +
    `--r1:${t.corners[0]};--r2:${t.corners[1]};--r3:${t.corners[2]};` +
    `--f-b:${t.font.latin};--f-h:${t.font.heading};--f-ar:${t.font.arabic};--f-har:${t.font.headingArabic};` +
    `--lh:1.65;--lhh:1.2;--ls:-.015em;--wrap:72rem;--pad:clamp(2.75rem,6.5vw,5.5rem)}` +
    `html:lang(ar) h1,html:lang(ar) h2,html:lang(ar) h3,html:lang(ar) h4{font-family:var(--f-har)}`;
  return minifyCss(fontFaces(t.webFonts) + vars + BASE_CSS + (STYLE_CSS[t.style] ?? STYLE_CSS.classic) + V2) + chromeCss;
}
