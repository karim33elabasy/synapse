// Site stylesheet from the resolved theme (T012). Fluid sizes, three breakpoints
// (mobile < 640 px, tablet 640–1023 px, desktop ≥ 1024 px), logical properties
// only (works for RTL and LTR), light and dark, system fonts.

import type { ResolvedTheme } from "./theme.ts";

const BP: Record<string, string> = {
  m: "(max-width:639.98px)",
  t: "(min-width:640px) and (max-width:1023.98px)",
  d: "(min-width:1024px)",
};

/** Per-breakpoint setting classes (`d-hide`, `t-sp-l`, `m-c-2`, `d-al-center`, `m-tx-s`). */
function settingRules(): string {
  let out = "";
  for (const b of ["m", "t", "d"]) {
    out += `.sec.${b}-c-1{--c${b}:1}.sec.${b}-c-2{--c${b}:2}.sec.${b}-c-3{--c${b}:3}.sec.${b}-c-4{--c${b}:4}`;
  }
  for (const [b, q] of Object.entries(BP)) {
    out += `@media ${q}{.${b}-hide{display:none!important}` +
      `.${b}-sp-s{--pad:clamp(1.25rem,3vw,2rem)}.${b}-sp-m{--pad:clamp(2.5rem,6vw,4.5rem)}.${b}-sp-l{--pad:clamp(4rem,9vw,7rem)}` +
      `.${b}-tx-s{--tx:.92}.${b}-tx-m{--tx:1}.${b}-tx-l{--tx:1.12}` +
      `.${b}-al-start{text-align:start}.${b}-al-center{text-align:center}` +
      `.${b}-al-center .head,.${b}-al-center .narrow{margin-inline:auto}.${b}-al-center .actions{justify-content:center}}`;
  }
  return out;
}

export const BASE_CSS = `
*,*::before,*::after{box-sizing:border-box}
html{-webkit-text-size-adjust:100%;text-size-adjust:100%;scroll-behavior:smooth;scroll-padding-top:5rem}
html:lang(ar){--f-b:var(--f-ar);--f-h:var(--f-har);--lh:1.85;--lhh:1.45;--ls:0}
[lang=ar]{font-family:var(--f-ar)}
body{margin:0;background:var(--bg);color:var(--fg);font-family:var(--f-b);font-size:clamp(1rem,.96rem + .2vw,1.0625rem);line-height:var(--lh);overflow-x:clip;-webkit-font-smoothing:antialiased}
h1,h2,h3{font-family:var(--f-h);line-height:var(--lhh);letter-spacing:var(--ls);margin:0 0 .5em;text-wrap:balance;overflow-wrap:anywhere}
p{margin:0 0 1em}
p:last-child{margin-bottom:0}
a{color:var(--p);text-underline-offset:.2em}
img{max-width:100%;height:auto}
.ic{width:1.25em;height:1.25em;fill:currentColor;flex:none}
[dir=rtl] .flip{transform:scaleX(-1)}
.wrap{width:min(100% - 2.5rem,var(--wrap));margin-inline:auto}
.narrow{max-width:48rem}
.skip{position:absolute;inset-inline-start:1rem;top:-4rem;z-index:50;background:var(--p);color:var(--onp);padding:.6rem 1rem;border-radius:var(--r1)}
.skip:focus{top:1rem}
:focus-visible{outline:3px solid var(--a);outline-offset:2px}
[hidden]{display:none!important}
.btn{display:inline-flex;align-items:center;justify-content:center;gap:.5em;min-height:2.75rem;padding:.55em 1.15em;border-radius:var(--r3);border:2px solid transparent;font:inherit;font-weight:650;line-height:1.2;text-decoration:none;cursor:pointer;transition:transform .15s,filter .15s;max-width:100%}
.btn:hover{filter:brightness(1.08)}
.btn:active{transform:translateY(1px)}
.btn span{overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.btn-p{background:var(--p);color:var(--onp)}
.btn-o{border-color:currentColor;color:var(--p);background:transparent}
.btn-wa{background:#0e7a55;color:#fff}
.btn-lg{min-height:3.25rem;padding-inline:1.5em;font-size:1.05em}
.btn-sm{min-height:2.5rem;padding:.35em .85em;font-size:.95em}
.btn-block{width:100%}
.btn[disabled]{opacity:.6;cursor:progress}
.actions{display:flex;flex-wrap:wrap;gap:.75rem}
.top{position:sticky;top:0;z-index:20;background:color-mix(in srgb,var(--bg) 90%,transparent);-webkit-backdrop-filter:saturate(1.5) blur(10px);backdrop-filter:saturate(1.5) blur(10px);border-bottom:1px solid var(--line)}
.top-in{display:flex;align-items:center;gap:.75rem;min-height:4rem}
.brand{display:flex;align-items:center;gap:.6rem;min-width:0;flex:0 1 auto;color:var(--fg);text-decoration:none;font-weight:750}
.brand-name{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;font-size:1.08rem}
.brand img{width:2.5rem;height:2.5rem;object-fit:contain;border-radius:var(--r1)}
.mono{display:grid;place-items:center;flex:none;width:2.5rem;height:2.5rem;border-radius:var(--r2);background:linear-gradient(135deg,var(--brand),var(--brand2));color:#fff;font-weight:800;font-size:1.15rem}
.nav{display:none;gap:1.1rem;margin-inline-start:auto;min-width:0}
.nav a{color:var(--fg);text-decoration:none;font-weight:550;opacity:.85;white-space:nowrap;font-size:.95rem}
.nav a:hover{color:var(--p);opacity:1}
.top-end{display:flex;align-items:center;gap:.5rem;margin-inline-start:auto;flex:none}
.langs{display:flex;gap:.25rem}
.langs a{display:inline-flex;align-items:center;gap:.35rem;min-height:2.5rem;padding:.3rem .65rem;border-radius:var(--r3);border:1px solid var(--line);color:var(--fg);text-decoration:none;font-size:.92rem;font-weight:600}
.top-call{display:none}.top-call .num{display:none}
.menu{position:relative}
.menu summary{list-style:none;display:grid;place-items:center;width:2.5rem;height:2.5rem;border-radius:var(--r2);border:1px solid var(--line);cursor:pointer;color:var(--fg)}
.menu summary::-webkit-details-marker{display:none}
.menu nav{position:absolute;inset-inline-end:0;top:calc(100% + .5rem);display:grid;min-width:13rem;padding:.4rem;background:var(--card);border:1px solid var(--line);border-radius:var(--r2);box-shadow:0 18px 40px -18px rgba(2,6,23,.35)}
.menu nav a{padding:.65rem .85rem;border-radius:var(--r1);color:var(--fg);text-decoration:none;font-weight:550}
.menu nav a:hover{background:var(--soft)}
@media (min-width:640px){.top-call{display:inline-flex}.top-call .num{display:inline}}
@media (min-width:1180px){.nav{display:flex}.has-nav .top-end{margin-inline-start:0}.menu{display:none}}
.sec{--cm:1;--ct:2;--cd:3;padding-block:var(--pad);font-size:calc(1em * var(--tx,1))}
.head{max-width:44rem;margin-bottom:clamp(1.5rem,3vw,2.5rem)}
.head h2,.narrow>h2{font-size:clamp(1.55rem,1.2rem + 1.5vw,2.35rem)}
.intro{color:var(--muted);font-size:1.05em}
.grid{display:grid;gap:clamp(.75rem,2vw,1.25rem);margin:0;padding:0;list-style:none;grid-template-columns:repeat(var(--cm),minmax(0,1fr))}
@media (min-width:640px){.grid{grid-template-columns:repeat(var(--ct),minmax(0,1fr))}}
@media (min-width:1024px){.grid{grid-template-columns:repeat(var(--cd),minmax(0,1fr))}}
.s-doctors{--cd:4}
.s-hours{--cd:2}
.grid.branches.one{grid-template-columns:minmax(0,1fr);max-width:44rem}
.card,.svc,.doc{background:var(--card);border:1px solid var(--line);border-radius:var(--r2)}
.svc{display:flex;align-items:center;gap:.8rem;padding:.85rem 1rem}
.svc-ic{display:grid;place-items:center;flex:none;width:2.25rem;height:2.25rem;border-radius:var(--r1);background:var(--soft);color:var(--p)}
.svc-name{flex:1;min-width:0;font-weight:600;overflow-wrap:anywhere}
.price{flex:none;font-weight:750;color:var(--p);white-space:nowrap;font-variant-numeric:tabular-nums}
.group{padding:1.25rem 1.35rem}
.group h3{display:flex;align-items:center;gap:.6rem;font-size:1.12rem;margin-bottom:.6rem}
.group h3 .ic{width:2rem;height:2rem;padding:.4rem;border-radius:var(--r1);background:var(--soft);color:var(--p)}
.rows{list-style:none;margin:0;padding:0}
.rows li{display:flex;justify-content:space-between;align-items:baseline;gap:1rem;padding:.6rem 0;border-bottom:1px dashed var(--line)}
.rows li:last-child{border-bottom:0}
.rows .svc-name{font-weight:550}
.doc{display:flex;align-items:center;gap:1rem;padding:1.1rem}
.av{display:grid;place-items:center;flex:none;width:3.5rem;height:3.5rem;border-radius:50%;background:linear-gradient(135deg,var(--brand),var(--brand2));color:#fff;font-size:1.4rem;font-weight:750}
.doc-t{min-width:0}
.doc h3{font-size:1.05rem;margin:0;overflow-wrap:anywhere}
.doc p{margin:.2rem 0 0;color:var(--muted);font-size:.92rem}
.branch{padding:clamp(1.1rem,3vw,1.6rem)}
.branch h3{font-size:1.2rem}
.line{display:flex;align-items:flex-start;gap:.6rem;margin:.45rem 0}
.line .ic{color:var(--p);margin-top:.25em}
.hours{display:grid;margin:1rem 0 0}
.hours>div{display:flex;flex-wrap:wrap;justify-content:space-between;gap:.25rem 1rem;padding:.55rem 0;border-bottom:1px dashed var(--line)}
.hours>div:last-child{border-bottom:0}
.hours dt{font-weight:600}
.hours dd{margin:0;color:var(--muted);font-variant-numeric:tabular-nums}
.hours .off dd{color:var(--a)}
.more{display:inline-flex;align-items:center;gap:.4rem;margin-top:1rem;font-weight:650;text-decoration:none}
.prose{font-size:1.05em}
.prose p{max-width:68ch}
.offer{position:relative;overflow:hidden;padding:clamp(1.6rem,5vw,3.5rem);border-radius:var(--r2);background:linear-gradient(135deg,var(--brand),var(--brand2));color:#fff}
.offer::after{content:"";position:absolute;inset-inline-end:-5rem;top:-5rem;width:16rem;height:16rem;border-radius:50%;background:rgba(255,255,255,.12)}
.offer>*{position:relative;z-index:1}
.offer h2{font-size:clamp(1.8rem,1.3rem + 2.4vw,3rem);max-width:30ch}
.offer-body{font-size:1.1em;max-width:52ch;opacity:.95}
.offer .note{font-size:.9rem;opacity:.85;margin-top:1rem}
.offer .actions{margin-top:1.5rem}
.offer .btn-p{background:#fff;color:var(--brand)}
.badge{display:inline-flex;align-items:center;gap:.4rem;margin-bottom:1rem;padding:.3rem .85rem;border-radius:999px;background:rgba(255,255,255,.18);font-weight:650;font-size:.92rem}
.faq{display:grid;gap:.75rem}
.qa{background:var(--card);border:1px solid var(--line);border-radius:var(--r2)}
.qa summary{display:flex;justify-content:space-between;align-items:center;gap:1rem;padding:1rem 1.2rem;font-weight:650;cursor:pointer;list-style:none}
.qa summary::-webkit-details-marker{display:none}
.qa summary::after{content:"+";flex:none;font-size:1.5em;line-height:1;color:var(--p)}
.qa[open] summary::after{content:"\\2212"}
.ans{padding:0 1.2rem 1.1rem;color:var(--muted)}
.form-card{max-width:46rem;margin-inline:auto;padding:clamp(1.25rem,4vw,2.5rem);background:var(--card);border:1px solid var(--line);border-radius:var(--r2);box-shadow:0 18px 40px -24px rgba(2,6,23,.3)}
.form-card .head{margin-bottom:1.5rem}
.f-grid{display:grid;gap:1rem;grid-template-columns:minmax(0,1fr)}
@media (min-width:640px){.f-grid{grid-template-columns:repeat(2,minmax(0,1fr))}.fld.wide{grid-column:1/-1}}
.fld label{display:block;margin-bottom:.35rem;font-weight:600;font-size:.95rem}
.fld small{font-weight:400;color:var(--muted)}
.fld label.chk{display:flex;gap:.5rem;align-items:flex-start;font-weight:400}.f-other{grid-column:1/-1}.f-other[hidden]{display:none}
input,select,textarea{width:100%;min-height:3rem;padding:.65rem .85rem;font:inherit;color:var(--fg);background:var(--bg);border:1.5px solid var(--line);border-radius:var(--r1)}
textarea{min-height:6rem;resize:vertical}
input:focus,select:focus,textarea:focus{outline:none;border-color:var(--p);box-shadow:0 0 0 3px color-mix(in srgb,var(--p) 25%,transparent)}
[aria-invalid=true]{border-color:var(--err)}
.hp{position:absolute;inset-inline-start:-10000px;width:1px;height:1px;overflow:hidden}
.ts-box:not(:empty){margin-top:1rem}
.consent{margin:1rem 0;font-size:.88rem;color:var(--muted)}
.f-msg{margin:.75rem 0 0;font-weight:600}
.f-msg:empty{display:none}
.f-msg.ok{color:var(--ok)}
.f-msg.err{color:var(--err)}
.f-closed{text-align:center}
.f-closed p{font-weight:650;margin-bottom:1rem}
.f-closed .actions{justify-content:center}
.bk-steps{display:grid;gap:1.25rem}
.bk-step{margin:0;padding:0;border:0;min-width:0}
.bk-step legend{padding:0;margin-bottom:.6rem;font-weight:700}
.chips{display:flex;flex-wrap:wrap;gap:.5rem}
.chip{position:relative;display:inline-flex;flex-direction:column;justify-content:center;min-height:2.75rem;padding:.45rem .9rem;border:1.5px solid var(--line);border-radius:var(--r1);background:var(--bg);cursor:pointer;line-height:1.3}
.chip input{position:absolute;inset:0;width:100%;height:100%;min-height:0;margin:0;opacity:0;cursor:pointer}
.chip small{color:var(--muted);font-size:.82rem}
.chip:has(input:checked){border-color:var(--p);background:var(--soft);box-shadow:inset 0 0 0 1px var(--p)}
.chip:has(input:focus-visible){outline:3px solid var(--a);outline-offset:2px}
.chip-t{font-weight:600}
.bk-link{margin-top:1rem;padding:0;border:0;background:none;color:var(--p);font:inherit;text-decoration:underline;text-underline-offset:.2em;cursor:pointer}
.bk-done h3{font-size:1.4rem}
.bk-sum{display:grid;gap:.4rem;margin:1rem 0}
.bk-sum div{display:flex;flex-wrap:wrap;gap:.25rem 1rem;padding:.5rem 0;border-bottom:1px dashed var(--line)}
.bk-sum dt{font-weight:650;min-width:8rem}
.bk-sum dd{margin:0}
.bk-fee{margin:.75rem 0;padding:.6rem .8rem;border-radius:var(--r1);background:var(--soft);font-weight:650}
.band{display:flex;flex-wrap:wrap;align-items:center;justify-content:space-between;gap:1rem 2rem;padding:clamp(1.25rem,4vw,2rem);border-radius:var(--r2);background:var(--soft);border:1px solid var(--line)}
.band h2{margin:0;font-size:clamp(1.3rem,1.1rem + 1vw,1.8rem)}
.hero{padding-block:clamp(2.5rem,7vw,6rem)}
.hero-in{display:grid;gap:2rem;align-items:center}
@media (min-width:1024px){.hero-in.has-card{grid-template-columns:minmax(0,1.45fr) minmax(0,1fr);gap:3.5rem}}
.hero h1{font-size:clamp(2rem,1.35rem + 3vw,3.6rem);line-height:1.15}
html:lang(ar) .hero h1{line-height:1.35}
.eyebrow{display:inline-block;margin-bottom:1rem;padding:.3rem .85rem;border-radius:999px;background:var(--soft);color:var(--p);font-weight:700;font-size:.92rem}
.lead{max-width:40rem;font-size:clamp(1.05rem,1rem + .4vw,1.25rem);color:var(--muted)}
.hero .actions{margin-top:1.75rem}
.hero-card{padding:1.5rem;background:var(--card);border:1px solid var(--line);border-radius:var(--r2);box-shadow:0 24px 48px -28px rgba(2,6,23,.35)}
.hero-media img{display:block;width:100%;aspect-ratio:4/3;object-fit:cover;border-radius:var(--r2)}
.gal-it{margin:0}.gal-it img{display:block;width:100%;aspect-ratio:4/3;object-fit:cover;border-radius:var(--r2);background:var(--soft)}
.gal-it figcaption{margin-top:.4rem;color:var(--muted);font-size:.92rem}
.tst{margin:0;height:100%;padding:1.25rem;background:var(--card);border:1px solid var(--line);border-radius:var(--r2)}
.tst blockquote{margin:0;font-size:1.02rem}.tst blockquote::before{content:"\\201C";display:block;font-size:2.2rem;line-height:1;color:var(--p)}
.tst figcaption{margin-top:.75rem;font-weight:700;color:var(--muted)}
.bas{display:grid;gap:1.5rem;margin:0;padding:0;list-style:none}
.ba{display:grid;grid-template-columns:1fr 1fr;gap:.75rem}
.ba figure{margin:0;position:relative}.ba img{display:block;width:100%;aspect-ratio:4/3;object-fit:cover;border-radius:var(--r2);background:var(--soft)}
.ba figcaption{position:absolute;inset-block-start:.5rem;inset-inline-start:.5rem;padding:.15rem .6rem;border-radius:999px;background:rgba(15,23,42,.75);color:#fff;font-size:.85rem;font-weight:700}
.ba-cap{grid-column:1/-1;margin:0;color:var(--muted)}
.hero-logo{display:block;margin:0 auto 1rem;object-fit:contain}
.stats{display:grid;grid-template-columns:repeat(auto-fit,minmax(5.5rem,1fr));gap:.75rem;margin:0;padding:0;list-style:none;text-align:center}
.stats li{padding:1rem .5rem;border-radius:var(--r1);background:var(--soft)}
.stats b{display:block;font-size:2rem;line-height:1.1;color:var(--p);font-variant-numeric:tabular-nums}
.stats span{color:var(--muted);font-size:.9rem}
.foot{padding-block:2.5rem;background:#0b1220;color:#cbd5e1}
.foot-in{display:flex;flex-wrap:wrap;justify-content:space-between;align-items:flex-start;gap:1.5rem}
.foot-name{margin-bottom:.4rem;color:#fff;font-weight:750;font-size:1.1rem}
.foot-text{font-size:.92rem;max-width:40rem}
.foot-links{display:flex;flex-wrap:wrap;gap:.5rem 1.25rem}
.foot a{color:#e2e8f0}
.dock{position:fixed;inset-inline:0;bottom:0;z-index:30;display:flex;gap:.5rem;padding:.55rem .75rem calc(.55rem + env(safe-area-inset-bottom));background:var(--card);border-top:1px solid var(--line);box-shadow:0 -8px 24px -14px rgba(2,6,23,.35)}
.dock .btn{flex:1 1 0;min-width:0;min-height:2.9rem;padding-inline:.4em;gap:.3em;font-size:.9rem}.dock .ic{width:1.1em;height:1.1em}
body.has-dock{padding-bottom:4.4rem}
@media (min-width:1024px){.dock{display:none}body.has-dock{padding-bottom:0}}
.nf{min-height:50vh;display:grid;place-items:center;text-align:center}
@media (prefers-reduced-motion:reduce){html{scroll-behavior:auto}.btn{transition:none}}
`;

export const STYLE_CSS: Record<string, string> = {
  classic: `
.st-classic .s-hero{background:linear-gradient(180deg,var(--soft),var(--bg))}
.st-classic main>.sec:nth-child(even):not(.s-hero):not(.s-offer){background:var(--soft)}
.st-classic main>.sec:nth-child(even) .band{background:var(--card)}
.st-classic .head h2::after{content:"";display:block;width:3rem;height:.25rem;margin-top:.6rem;border-radius:2px;background:var(--a)}
.st-classic .d-al-center .head h2::after,.st-classic .t-al-center .head h2::after,.st-classic .m-al-center .head h2::after{margin-inline:auto}
`,
  bold: `
.st-bold .s-hero{color:#fff;background:radial-gradient(circle at 88% 12%,rgba(255,255,255,.16) 0 16%,transparent 16.5%),radial-gradient(circle at 6% 94%,rgba(255,255,255,.1) 0 22%,transparent 22.5%),linear-gradient(135deg,var(--brand),var(--brand2));border-end-start-radius:clamp(1.5rem,6vw,4rem);border-end-end-radius:clamp(1.5rem,6vw,4rem)}
.st-bold .s-hero .lead{color:rgba(255,255,255,.9)}
.st-bold .s-hero .eyebrow{background:rgba(255,255,255,.16);color:#fff}
.st-bold .s-hero .btn-p{background:#fff;color:var(--brand)}
.st-bold .s-hero .btn-o{color:#fff;border-color:rgba(255,255,255,.75)}
.st-bold .hero-card{background:rgba(255,255,255,.12);border-color:rgba(255,255,255,.28);color:#fff;box-shadow:none}
.st-bold .stats li{background:rgba(255,255,255,.14)}
.st-bold .stats b{color:#fff}
.st-bold .stats span{color:rgba(255,255,255,.88)}
.st-bold .head{text-align:center;margin-inline:auto}
.st-bold .svc{flex-direction:column;justify-content:center;text-align:center;padding:1.5rem 1rem;border:0;box-shadow:0 12px 30px -18px rgba(2,6,23,.35)}
.st-bold .svc-ic{width:3.25rem;height:3.25rem;border-radius:50%;background:linear-gradient(135deg,var(--brand),var(--brand2));color:#fff}
.st-bold .svc-ic .ic{width:1.6rem;height:1.6rem}
.st-bold .doc{flex-direction:column;text-align:center;padding:1.75rem 1rem;border:0;box-shadow:0 12px 30px -18px rgba(2,6,23,.35)}
.st-bold .av{width:5rem;height:5rem;font-size:2rem}
.st-bold .card{border:0;box-shadow:0 12px 30px -18px rgba(2,6,23,.35)}
.st-bold .s-services{--ct:3;--cm:2}
.st-bold .group h3 .ic{border-radius:50%;background:linear-gradient(135deg,var(--brand),var(--brand2));color:#fff}
.st-bold .band{background:linear-gradient(135deg,var(--soft),var(--bg))}
`,
  landing: `
.st-landing{--wrap:62rem}
.st-landing .s-hero{text-align:center;background:linear-gradient(180deg,var(--soft) 0,var(--bg) 100%);border-bottom:1px solid var(--line)}
.st-landing .hero-in{justify-items:center}
.st-landing .hero h1{max-width:20ch;margin-inline:auto;font-size:clamp(2.2rem,1.4rem + 3.6vw,4rem)}
.st-landing .lead{margin-inline:auto}
.st-landing .actions{justify-content:center}
.st-landing .head{text-align:center;margin-inline:auto}
.st-landing .head h2{position:relative;padding-bottom:.6rem}
.st-landing .offer{text-align:center;border-radius:var(--r2)}
.st-landing .offer h2,.st-landing .offer-body{margin-inline:auto}
.st-landing .form-card{border-top:6px solid var(--p)}
.st-landing .s-services{--cd:2}
.st-landing .s-doctors{--cd:2}
.st-landing .band{justify-content:center;text-align:center;flex-direction:column}
`,
};

/** Builds `assets/site.css` for a theme. */
export function buildCss(t: ResolvedTheme): string {
  const p = t.palette;
  const vars = `:root{color-scheme:light dark;--brand:${p.primary};--brand2:${p.accent};--p:${p.primary};--a:${p.accent};--onp:${t.onPrimary};` +
    `--bg:#ffffff;--fg:#0f172a;--muted:#475569;--card:#ffffff;--line:#e2e8f0;--soft:${p.tint};--ok:#15803d;--err:#b91c1c;` +
    `--r1:${t.corners[0]};--r2:${t.corners[1]};--r3:${t.corners[2]};` +
    `--f-b:${t.font.latin};--f-h:${t.font.heading};--f-ar:${t.font.arabic};--f-har:${t.font.headingArabic};` +
    `--lh:1.65;--lhh:1.2;--ls:-.015em;--wrap:72rem;--pad:clamp(2.75rem,6.5vw,5.5rem)}` +
    `@media (prefers-color-scheme:dark){:root{--p:${p.primaryDark};--a:${p.accentDark};--onp:#0b1220;` +
    `--bg:#0b1220;--fg:#e5e7eb;--muted:#a3adbd;--card:#111a2e;--line:#22304d;--soft:#0f1b33;--ok:#4ade80;--err:#f87171}}`;
  const css = vars + BASE_CSS + (STYLE_CSS[t.style] ?? STYLE_CSS.classic) + settingRules();
  return minifyCss(css);
}

/** Whitespace-only minifier for our own CSS (deterministic). */
export function minifyCss(css: string): string {
  return css.replace(/\n+/g, "").replace(/\s*([{};,])\s*/g, "$1").replace(/;}/g, "}").trim() + "\n";
}
