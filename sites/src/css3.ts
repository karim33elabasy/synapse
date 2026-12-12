// The design-language stylesheet (spec 026): one stylesheet for every theme, written only against the theme tokens
// (CSS custom properties compiled from src/themes/*.ts by themes/index.ts), plus the chosen theme's own small
// stylesheet. RTL-first with logical properties only; phone-first where the research says so (header sheet, action
// bar, snap carousels); no gradients except photo overlays, art plates and noir's one glow; motion is quiet and off
// under `prefers-reduced-motion`. Class names are the contract of the widgets in render2.ts / widgets3.ts.

export const CSS3 = `
*,*::before,*::after{box-sizing:border-box}
html{-webkit-text-size-adjust:100%;text-size-adjust:100%;scroll-behavior:smooth;scroll-padding-top:6rem;color-scheme:var(--scheme,light)}
body{margin:0;background:var(--bg);color:var(--ink);font-family:var(--f-body);font-size:var(--fs-body);line-height:var(--lh-body);font-weight:400;overflow-x:clip;-webkit-font-smoothing:antialiased;text-rendering:optimizeLegibility}
html:lang(en) body{line-height:var(--lh-body-la)}
h1,h2,h3,h4{font-family:var(--f-head);color:var(--hc,var(--ink));margin:0;overflow-wrap:anywhere;text-wrap:balance}
h1{font-size:var(--fs-display);font-weight:var(--fw-display);line-height:var(--lh-display)}
h2{font-size:var(--fs-h2);font-weight:var(--fw-h2);line-height:var(--lh-h2)}
h3{font-size:var(--fs-h3);font-weight:var(--fw-h3);line-height:1.4}
h4{font-size:calc(var(--fs-body) * 1.1);font-weight:var(--fw-h3);line-height:1.45}
html:lang(en) h1{line-height:var(--lh-display-la);letter-spacing:var(--ls-display)}
html:lang(en) h2{line-height:var(--lh-h2-la);letter-spacing:calc(var(--ls-display) / 2)}
h1 b,h2 b{font-weight:var(--fw-strong)}
.acc{font-style:normal;color:var(--brand-text)}
.tone-dark .acc,.sf-dark .acc,.sf-band .acc{color:var(--brand-on-dark)}
p{margin:0 0 1em}p:last-child{margin-bottom:0}
a{color:var(--brand-text);text-underline-offset:.22em;text-decoration-thickness:1px}
img{max-width:100%;height:auto}
.ic{width:1.2em;height:1.2em;fill:currentColor;flex:none;vertical-align:-.2em}
[dir=rtl] .flip{transform:scaleX(-1)}
.num,.price b,.pf b,.stt b{font-family:var(--f-num);font-variant-numeric:tabular-nums lining-nums}
.ltr{direction:ltr;unicode-bidi:isolate}
.skip{position:absolute;inset-inline-start:1rem;top:-4rem;z-index:60;background:var(--ink);color:var(--bg);padding:.6rem 1rem;border-radius:var(--r-sm)}
.skip:focus{top:1rem}
:focus-visible{outline:2px solid var(--focus);outline-offset:3px;border-radius:2px}
[hidden]{display:none!important}
.sr{position:absolute;width:1px;height:1px;overflow:hidden;clip-path:inset(50%);white-space:nowrap}
.wrap{width:min(100% - 2 * var(--gut),var(--maxw));margin-inline:auto}

/* ---------------------------------------------------------------- buttons */
.btn{display:inline-flex;align-items:center;justify-content:center;gap:.6em;min-height:var(--btn-h);padding:0 1.45em;border-radius:var(--r-btn);border:1px solid transparent;font:500 var(--fs-btn)/1.1 var(--f-body);text-decoration:none;cursor:pointer;white-space:nowrap;max-width:100%;transition:background-color var(--dur) var(--ease),border-color var(--dur) var(--ease),color var(--dur) var(--ease),transform var(--dur) var(--ease)}
.btn span{overflow:hidden;text-overflow:ellipsis}
.btn .ic{width:1.15em;height:1.15em}
.btn-p{background:var(--btn-bg);color:var(--btn-ink)}
.btn-p:hover{background:var(--btn-bg-h)}
.btn-o,.btn-wa,.btn-g{background:transparent;border-color:var(--line-2);color:var(--ink)}
.btn-o:hover,.btn-wa:hover,.btn-g:hover{border-color:var(--ink)}
.btn-wa .ic{color:var(--wa-ic)}
/* The filled WhatsApp button (variant whatsapp_fill): ad landings and WhatsApp-first heroes. WhatsApp green, white text (5.3:1). */
.btn-wa.btn-waf.btn-waf{background:#167a46;border-color:#167a46;color:#fff}.btn-wa.btn-waf.btn-waf .ic{color:#fff}.btn-wa.btn-waf.btn-waf:hover{background:#11633a;border-color:#11633a}
.btn-g{border-color:transparent;background:var(--sunken)}
.btn-s{background:var(--accent);color:var(--accent-ink)}
.btn-w{background:var(--bg);color:var(--ink)}
.btn-l{min-height:auto;padding:0;border:0;border-radius:0;background:none;color:var(--ink);text-decoration:underline;text-underline-offset:.3em}
.btn-lg{min-height:calc(var(--btn-h) + 4px);padding-inline:1.6em}
.btn-sm{min-height:calc(var(--btn-h) - 8px);padding-inline:1.05em;font-size:calc(var(--fs-btn) * .94)}
.btn-block{width:100%}
.btn[disabled]{opacity:.6;cursor:progress}
.btn .go{transition:transform var(--dur) var(--ease)}
.btn:hover .go{transform:translateX(3px)}[dir=rtl] .btn:hover .go{transform:translateX(-3px) scaleX(-1)}
.tone-dark .btn-o,.tone-dark .btn-wa,.sf-dark .btn-o,.sf-dark .btn-wa,.sf-band .btn-o,.sf-band .btn-wa{border-color:var(--line-2);color:var(--ink)}
.actions{display:flex;flex-wrap:wrap;gap:.75rem}

/* ---------------------------------------------------------------- sections, rows, columns */
.sc{position:relative;padding-block:var(--pad-normal)}
.sc>.in{position:relative;z-index:1;width:min(100% - 2 * var(--gut),var(--maxw));margin-inline:auto}
.sc.wide>.in{--maxw:calc(var(--container) + 160px)}
.sc.full>.in{width:100%;padding-inline:0}
.sc>.in>.rw+.rw{margin-top:var(--rg,clamp(2rem,4vw,3.5rem))}
.sc.sticky{position:sticky;top:0;z-index:30}
.sc+.sc.ruled,.sc.ruled{border-top:1px solid var(--line)}
.sf-sunken{background:var(--sunken)}
.sf-surface{background:var(--surface)}
.sf-dark,.sf-band{background:var(--band);color:var(--band-ink);--ink:var(--band-ink);--ink-2:var(--band-ink-2);--muted:var(--band-muted);--line:var(--band-line);--line-2:var(--band-line-2);--hc:var(--band-ink);--surface:var(--band-surface);--sunken:var(--band-surface);--btn-bg:var(--btn-bg-dark);--btn-ink:var(--btn-ink-dark);--btn-bg-h:var(--btn-bg-dark);--brand-text:var(--brand-on-dark);--field-bg:color-mix(in srgb,var(--band-ink) 9%,var(--band))}
.tone-dark{--ink:#fff;--ink-2:rgb(255 255 255/.82);--muted:rgb(255 255 255/.66);--line:rgb(255 255 255/.16);--line-2:rgb(255 255 255/.32);--hc:#fff;color:#fff}
.tone-dark a:not(.btn){color:#fff}
.rw{display:grid;gap:var(--gap,clamp(1.25rem,3vw,2.5rem));grid-template-columns:minmax(0,1fr)}
.l-1-1{grid-template-columns:repeat(2,minmax(0,1fr))}
.l-1-1-1{grid-template-columns:repeat(3,minmax(0,1fr))}
.l-1-1-1-1{grid-template-columns:repeat(4,minmax(0,1fr))}
.l-2-1{grid-template-columns:minmax(0,2fr) minmax(0,1fr)}
.l-1-2{grid-template-columns:minmax(0,1fr) minmax(0,2fr)}
.l-3-1{grid-template-columns:minmax(0,3fr) minmax(0,1fr)}
.l-1-3{grid-template-columns:minmax(0,1fr) minmax(0,3fr)}
.l-1-2-1{grid-template-columns:minmax(0,1fr) minmax(0,2fr) minmax(0,1fr)}
.l-7-5{grid-template-columns:minmax(0,7fr) minmax(0,5fr)}
.l-5-7{grid-template-columns:minmax(0,5fr) minmax(0,7fr)}
.l-8-4{grid-template-columns:minmax(0,8fr) minmax(0,4fr)}
.l-4-8{grid-template-columns:minmax(0,4fr) minmax(0,8fr)}
/* Tablet: four across become two; three across stay three down to 640 (no orphan card at 768). */
@media (max-width:1023.98px){.l-1-1-1-1{grid-template-columns:repeat(2,minmax(0,1fr))}.l-1-2-1{grid-template-columns:minmax(0,1fr)}}
/* Uneven splits stay side by side on a portrait tablet (photo | text at 768) and stack on phones; the strongly
   uneven 2-1 / 3-1 stack from 820 where their narrow column would be too thin. */
@media (max-width:820px){.l-2-1,.l-1-2,.l-3-1,.l-1-3{grid-template-columns:minmax(0,1fr)}}
@media (max-width:639.98px){.l-7-5,.l-5-7,.l-8-4,.l-4-8{grid-template-columns:minmax(0,1fr)}}
@media (max-width:639.98px){.rw{grid-template-columns:minmax(0,1fr)}}
/* Fix round 5 (CRITIQUE5 P1-B/C): a row that holds a form or a booking card is one column below 1024 — the copy at
   full width, the form under it (never a form squeezed to a 200 px column next to a 4-line H1). */
@media (max-width:1023.98px){.rw:has(>.cl .w-form,>.cl .w-booking){grid-template-columns:minmax(0,1fr)}}
/* A phone / tablet snap row bleeds to the screen edge by the gutter; where a section's inset is narrower (Bold at 640)
   the bleed never makes the page scroll sideways. */
main{overflow-x:clip}
/* …and below 1024 the display size is capped so an Arabic H1 runs to about three lines at 768 and at 390. */
@media (max-width:1023.98px){main h1,main .e.e-heading.lv-h1{font-size:min(var(--fs-display),3.6rem)}}
@media (max-width:639.98px){main h1,main .e.e-heading.lv-h1{font-size:min(var(--fs-display),2.5rem)}}
/* At 1024–1279 a hero H1 beside its form stays at most three lines too. */
@media (min-width:1024px) and (max-width:1279.98px){main .rw:has(>.cl .w-form,>.cl .w-booking) .e.e-heading.lv-h1{font-size:min(var(--fs-display),3.6rem)}}
/* A row that lost a column (nothing to show) closes up whatever split its own style keeps per breakpoint. */
.rw.rw-n{grid-template-columns:minmax(0,1fr)}
@media (min-width:640px){.rw.rw-n.l-1-1{grid-template-columns:repeat(2,minmax(0,1fr))}.rw.rw-n.l-1-1-1{grid-template-columns:repeat(3,minmax(0,1fr))}}
.cl{position:relative;display:flex;flex-direction:column;gap:var(--gap,1.1rem);min-width:0;align-items:stretch}
.cl>*{margin-block:0}
.cl>.e-buttons,.cl>.e-button{margin-top:.6rem}

/* ---------------------------------------------------------------- elements */
.e-heading{margin:0}
.e-heading.lv-h1{font-size:var(--fs-display)}
.e-text{overflow-wrap:anywhere;color:var(--ink-2)}
.e-text p{margin:0 0 .9em}.e-text p:last-child{margin:0}
.e-text ul,.e-text ol{margin:0 0 .9em;padding-inline-start:1.3em}
.lv-h1+.e-text,.lead,.e-text.lead{font-size:var(--fs-lead);line-height:var(--lh-lead);color:var(--ink-2);max-width:32em}
.tc-primary{color:var(--brand-text)}.tc-accent{color:var(--accent-text)}.tc-muted{color:var(--muted)}.tc-text{color:var(--ink)}.tc-white{color:#fff}
.eb{display:flex;align-items:center;gap:.75rem;margin:0;font:var(--fw-label) var(--fs-label)/1.4 var(--f-label);color:var(--eb-ink,var(--muted));align-self:var(--ai,flex-start)}
.eb .n{font-family:var(--f-latin);font-variant-numeric:lining-nums}
.eb.tagged{display:inline-flex;max-width:100%;gap:.6rem;padding:.3rem .35rem;padding-inline-end:1rem;border:1px solid var(--line-2);border-radius:999px;color:var(--ink-2);letter-spacing:normal;text-transform:none}
.eb.tagged .tag{flex:none;padding:.2rem .75rem;border-radius:999px;background:var(--btn-bg);color:var(--btn-ink);font-weight:600}
.badge2{display:inline-flex;align-items:center;gap:.45rem;align-self:var(--ai,flex-start);margin:0;padding:.25rem .75rem;border-radius:var(--r-sm);font-size:var(--fs-small);font-weight:500;line-height:1.5;background:var(--brand-soft);color:var(--brand-text)}
.badge2 .ic{width:1em;height:1em}
.tn-dark{background:var(--ink);color:var(--bg)}.tn-light{background:var(--surface);color:var(--ink);border:1px solid var(--line)}
.tn-success{background:var(--ok-soft);color:var(--ok)}.tn-accent{background:var(--accent);color:var(--accent-ink)}.tn-primary{background:var(--brand);color:var(--brand-ink)}
.tn-success::before{content:"";width:.5rem;height:.5rem;border-radius:50%;background:currentColor;box-shadow:0 0 0 3px var(--ok-soft)}
.e-image{position:relative;margin:0;border-radius:var(--img-r,var(--r-lg));overflow:hidden;background:var(--sunken)}
.e-image img{display:block;width:100%;height:100%;object-fit:cover;filter:var(--img-f,var(--grade))}
.e-image.ratio img,.e-image.ratio .plate{position:absolute;inset:0;height:100%}
.e-image figcaption{position:absolute;inset-inline-start:1rem;bottom:1rem;z-index:2;font:italic 400 var(--fs-small)/1.2 var(--f-latin);color:#fff}
.e-image.is-plate{background:none}
.m-arch{--img-r:var(--r-arch)}.m-round{--img-r:var(--r-lg)}.m-none{--img-r:0}.m-blob{--img-r:58% 42% 46% 54%/48% 56% 44% 52%}
.e-image .ov{position:absolute;inset:0;z-index:1;background:var(--overlay);pointer-events:none}
.grain::after,.e-image.grain::after{content:"";position:absolute;inset:0;z-index:2;pointer-events:none;opacity:var(--grain);mix-blend-mode:overlay;background-image:var(--grain-img);background-size:160px}
.e-divider{border:0;margin-inline:var(--mi,0 auto);height:0}
.e-spacer{display:block}
.e-list{list-style:none;margin:0;padding:0;display:grid;gap:.7rem;color:var(--ink-2)}
.e-list li{display:flex;gap:.65rem;align-items:flex-start}
.e-list .ic{flex:none;margin-top:.28em;color:var(--brand-text);width:1.1em;height:1.1em}
.e-list.ol{counter-reset:n}
.e-list.ol li::before{counter-increment:n;content:counter(n,decimal-leading-zero);flex:none;min-width:2rem;font:400 var(--fs-small)/1.9 var(--f-latin);color:var(--muted);font-variant-numeric:lining-nums}
.hairline-list.e-list,.hairline-list .e-list{gap:0;border-top:1px solid var(--line)}
.hairline-list.e-list li,.hairline-list .e-list li{padding-block:.95rem;border-bottom:1px solid var(--line)}
.cols-2.e-list{grid-template-columns:repeat(2,minmax(0,1fr));column-gap:2rem}
@media (max-width:639.98px){.cols-2.e-list{grid-template-columns:minmax(0,1fr)}}
/* Steps (number, bold title, muted line, duration): a hairline timeline; horizontal side by side from tablet up. */
.e-steps{display:grid;gap:0;margin:0;padding:0;list-style:none;counter-reset:none}
.e-steps>li{display:grid;grid-template-columns:2.75rem minmax(0,1fr);gap:1rem;padding-block:1.1rem;border-top:1px solid var(--line)}
.e-steps>li:last-child{border-bottom:1px solid var(--line)}
.e-steps .n{font:var(--fw-num) 1.35rem/1.2 var(--f-num);color:var(--brand-text);font-variant-numeric:tabular-nums}
.e-steps b{display:block;font:var(--fw-h3) calc(var(--fs-h3) * .8)/1.35 var(--f-head);color:var(--ink)}
.e-steps .ln{display:block;margin-top:.3rem;color:var(--muted)}
.e-steps small{display:inline-flex;align-items:center;gap:.35rem;margin-top:.5rem;font-size:var(--fs-small);color:var(--ink-2)}
.e-steps.hz{container-type:inline-size}
@media (min-width:640px){.e-steps.hz{grid-template-columns:repeat(auto-fit,minmax(12rem,1fr));gap:1.5rem}.e-steps.hz>li{grid-template-columns:minmax(0,1fr);gap:.6rem;border-bottom:0;padding-top:1.25rem;border-top:2px solid var(--ink)}}
.e-quote{margin:0;padding:0;border:0}
.e-quote blockquote{margin:0;font:var(--fw-quote) var(--fs-quote)/1.6 var(--f-head);color:var(--ink)}
.e-quote blockquote::before{content:"\\201D";display:block;height:.62em;margin-bottom:.15em;font:400 2.6em/1 var(--f-latin);color:var(--brand-text)}
.e-quote figcaption{margin-top:1.1rem;color:var(--muted);font-size:var(--fs-small)}
.e-counter{display:flex;flex-direction:column;align-items:var(--ai,flex-start)}
.e-counter b{font:var(--fw-num) var(--fs-num)/1 var(--f-num);color:var(--ink);font-variant-numeric:tabular-nums lining-nums}
.e-counter>span{margin-top:.5rem;color:var(--muted);font-size:var(--fs-small)}
.e-countdown{display:flex;flex-direction:column;align-items:var(--ai,flex-start);gap:.5rem}
.cd{display:flex;gap:.5rem;direction:ltr}
.cd span{display:grid;min-width:4.25rem;padding:.6rem .5rem;border-top:1px solid var(--line-2);text-align:center;font-size:.8rem;color:var(--muted)}
.cd b{display:block;font:var(--fw-num) 1.9rem/1.1 var(--f-num);color:var(--ink);font-variant-numeric:tabular-nums}
.cd-date{margin:0;color:var(--ink-2)}
.emb{position:relative;width:100%;aspect-ratio:16/9;border-radius:var(--r-lg);overflow:hidden;background:var(--band)}
.emb.r-4-3{aspect-ratio:4/3}.emb.r-1-1{aspect-ratio:1/1}.emb.r-9-16{aspect-ratio:9/16;max-width:24rem}
.emb.map{aspect-ratio:auto;height:auto;min-height:10rem;background:var(--sunken);border:1px solid var(--line)}
.emb.map .emb-f{position:relative;inset:auto;min-height:inherit;height:100%;padding:1.5rem;gap:.5rem}
.emb-a{position:relative;font-size:var(--fs-sm,.95rem);color:var(--muted);max-width:36ch;line-height:1.5}
.emb.map .emb-t{font-weight:600;text-decoration:underline;text-underline-offset:3px;text-decoration-thickness:1px}
.emb iframe{position:absolute;inset:0;width:100%;height:100%;border:0}
.emb-f{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:.75rem;color:#fff;text-decoration:none;text-align:center;padding:1rem}
.emb.map .emb-f{color:var(--ink)}
.emb.map .plate{position:absolute;inset:0}
.emb-f img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;opacity:.75;filter:var(--grade)}
.emb-play{position:relative;display:grid;place-items:center;width:4rem;height:4rem;border-radius:50%;background:var(--bg);color:var(--ink);border:1px solid var(--line)}
.emb-play .ic{width:1.5rem;height:1.5rem}
.emb-t{position:relative;font-weight:500;max-width:30ch}
.e-social{display:flex;flex-wrap:wrap;gap:.5rem;justify-content:var(--jc,flex-start)}
.e-social a{display:grid;place-items:center;width:2.5rem;height:2.5rem;border-radius:50%;border:1px solid var(--line-2);color:var(--ink)}
.e-social.sq a{border-radius:var(--r-sm)}.e-social.pl a{border:0}
.e-embed{position:relative;width:100%;border-radius:var(--r-lg);overflow:hidden;background:var(--sunken);border:1px solid var(--line)}
.e-embed iframe{display:block;width:100%;height:100%;border:0}
.e-embed.s-16-9{aspect-ratio:16/9}.e-embed.s-4-3{aspect-ratio:4/3}.e-embed.s-1-1{aspect-ratio:1/1;max-width:36rem}.e-embed.s-9-16{aspect-ratio:9/16;max-width:24rem}
.e-embed.s-sm{height:20rem}.e-embed.s-md{height:30rem}.e-embed.s-lg{height:42rem}.e-embed.s-xl{height:min(60rem,90vh)}
.emb-ph{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:.4rem;color:var(--muted);text-align:center;padding:1rem}
.emb-ph b{color:var(--ink);direction:ltr}.emb-ph svg{width:1.75rem;height:1.75rem}
.e-table{width:100%}.tb-w{overflow-x:auto;-webkit-overflow-scrolling:touch;border:1px solid var(--line);border-radius:var(--r-lg)}
.e-table table{width:100%;border-collapse:collapse;font-size:var(--fs-sm,.95rem);line-height:1.5}
.e-table caption{caption-side:top;text-align:start;padding:.75rem 1rem;font-weight:600;color:var(--ink)}
.e-table th,.e-table td{padding:.75rem 1rem;text-align:start;vertical-align:top;border-bottom:1px solid var(--line);min-width:6rem}
.e-table thead th{background:var(--sunken);color:var(--ink);font-weight:600;white-space:nowrap}
.e-table tbody th{font-weight:600;color:var(--ink)}.e-table tbody tr:last-child>*{border-bottom:0}
.e-table.zebra tbody tr:nth-child(even){background:var(--sunken)}
.e-accordion,.fq-list{border-top:1px solid var(--line)}
.qa{border-bottom:1px solid var(--line)}
.qa summary{display:flex;justify-content:space-between;align-items:center;gap:1rem;padding:1.15rem 0;font:var(--fw-h3) calc(var(--fs-body) * 1.08)/1.5 var(--f-head);cursor:pointer;list-style:none;color:var(--ink)}
.qa summary::-webkit-details-marker{display:none}
.qa summary::after{content:"+";flex:none;display:grid;place-items:center;width:2rem;height:2rem;border:1px solid var(--line-2);border-radius:50%;font:300 1.25rem/1 var(--f-body);color:var(--ink);transition:transform var(--dur) var(--ease)}
.qa[open] summary::after{transform:rotate(45deg)}
.ans{padding:0 0 1.25rem;color:var(--ink-2);max-width:42em}
.e-tabs .tl{display:none;flex-wrap:wrap;gap:.5rem;margin-bottom:1.5rem}
.js .e-tabs .tl{display:flex}
.e-tabs .tl button{padding:.5rem 1.05rem;border:1px solid var(--line-2);border-radius:var(--r-sm);background:none;font:inherit;font-size:var(--fs-small);color:var(--ink-2);cursor:pointer;min-height:2.6rem}
.e-tabs .tl button[aria-selected=true]{background:var(--ink);border-color:var(--ink);color:var(--bg)}
.e-tabs .tp>h3{font-size:var(--fs-h3);margin-bottom:.6rem}.js .e-tabs .tp>h3{display:none}
.e-tabs .tp+.tp{margin-top:1.5rem}.js .e-tabs .tp+.tp{margin-top:0}
.e-card{position:relative;display:flex;flex-direction:column;height:100%;background:var(--surface);border:1px solid var(--line);border-radius:var(--r-md);overflow:hidden;transition:border-color var(--dur) var(--ease),transform var(--dur) var(--ease)}
.e-card:hover{border-color:var(--line-2)}
.e-card>img,.e-card>.plate{display:block;width:100%;aspect-ratio:4/3;object-fit:cover;filter:var(--grade)}
.e-card .cb{display:flex;flex-direction:column;gap:.45rem;padding:1.5rem;flex:1}
.e-card h3{font-size:var(--fs-h3)}
.e-card .e-text{font-size:var(--fs-small)}
.e-card .ib{display:inline-flex;color:var(--brand-text);margin-bottom:.35rem}.e-card .ib .ic{width:1.5rem;height:1.5rem}
.e-card .more{margin-top:auto;padding-top:.75rem;display:inline-flex;align-items:center;gap:.4rem;font-weight:500;color:var(--ink);text-decoration:none}
.flat.e-card,.flat .e-card{background:none;border:0;border-radius:0}.flat.e-card .cb,.flat .e-card .cb{padding:.75rem 0 0}
.e-logos{display:flex;flex-wrap:wrap;align-items:center;justify-content:var(--jc,flex-start);gap:1.25rem 2.5rem;margin:0;padding:0;list-style:none}
.e-logos img{display:block;height:2.5rem;width:auto;max-width:9rem;object-fit:contain;filter:grayscale(1);opacity:.7;transition:filter var(--dur),opacity var(--dur)}
.e-logos li:hover img{filter:none;opacity:1}
.e-menu{display:flex;flex-wrap:wrap;gap:.5rem 1.5rem;justify-content:var(--jc,flex-start)}
.e-menu.col{flex-direction:column}
.e-menu a{color:inherit;text-decoration:none}
.e-slides{position:relative}
.e-slides .ss{display:flex;overflow-x:auto;scroll-snap-type:x mandatory;border-radius:var(--r-lg);scrollbar-width:none}
.e-slides .ss::-webkit-scrollbar{display:none}
.e-slides figure{flex:0 0 100%;margin:0;scroll-snap-align:start;position:relative}
.e-slides img{display:block;width:100%;aspect-ratio:var(--sr,16/9);object-fit:cover;filter:var(--grade)}
.e-slides figcaption{position:absolute;inset-inline:0;bottom:0;padding:1rem 1.25rem;background:var(--overlay);color:#fff}
.e-slides .dots{display:flex;justify-content:center;gap:.4rem;margin-top:.75rem}
.e-slides .dots a{width:.5rem;height:.5rem;border-radius:50%;background:var(--line-2)}
.e-logo{display:flex;justify-content:var(--jc,flex-start)}
.e-logo a,.e-logo>span{display:inline-flex;align-items:center;gap:.6rem;color:inherit;text-decoration:none;font:var(--fw-h3) 1.2rem/1 var(--f-head)}
.e-logo img{width:var(--lsz,48px);height:var(--lsz,48px);object-fit:contain}
.e-icon{display:flex;justify-content:var(--jc,flex-start);color:var(--brand-text)}
.e-icon .ib{display:inline-grid;place-items:center}
.e-icon .ib.sh-circle,.e-icon .ib.sh-square{width:calc(var(--isz,40px) * 1.6);height:calc(var(--isz,40px) * 1.6);border:1px solid var(--line-2);border-radius:50%}
.e-icon .ib.sh-square{border-radius:var(--r-sm)}
.e-icon .ic{width:var(--isz,40px);height:var(--isz,40px)}
.e-callout{display:flex;flex-direction:column;gap:.15rem;padding:1rem 1.15rem;background:var(--surface);border:1px solid var(--line);border-radius:var(--r-md);box-shadow:var(--el-float);color:var(--ink);max-width:19rem}
.e-callout .k{display:flex;align-items:center;gap:.5rem;font-size:var(--fs-small);color:var(--muted)}
.e-callout .k.dot::before{content:"";width:.5rem;height:.5rem;border-radius:50%;background:var(--ok);box-shadow:0 0 0 4px var(--ok-soft)}
.e-callout .v{font:var(--fw-h3) calc(var(--fs-h3) * .92)/1.35 var(--f-head)}
.e-callout .s{font-size:var(--fs-small);color:var(--ink-2)}
.e-callout .stars{color:var(--star);letter-spacing:1px}
.overlap-corner{position:absolute;z-index:3;inset-inline-start:-2.75rem;bottom:3rem}
.overlap-end{position:absolute;z-index:3;inset-inline-end:-1.25rem;bottom:4rem}
.overlap-top{position:absolute;z-index:3;inset-inline-start:1.25rem;top:1.25rem}
@media (max-width:820px){.overlap-corner,.overlap-end{position:relative;inset:auto;margin:-3.25rem .75rem 0;max-width:none;flex-direction:row;flex-wrap:wrap;align-items:center;justify-content:space-between}.overlap-corner .k,.overlap-end .k{flex-basis:100%}}
.vcap{position:absolute;z-index:2;inset-inline-end:-1.75rem;top:2.25rem;writing-mode:vertical-rl;font:italic 400 var(--fs-small)/1 var(--f-latin);color:var(--muted);letter-spacing:.04em}
[dir=rtl] .vcap{inset-inline-end:auto;inset-inline-start:-1.75rem}
@media (max-width:1023.98px){.vcap{display:none}}
.e-proof,.pf{display:grid;grid-template-columns:repeat(var(--pfn,3),auto);justify-content:start;margin:0;padding:0;list-style:none;border-top:1px solid var(--line)}
.pf li{padding-top:1.25rem;padding-inline-end:2.25rem;margin-inline-end:2.25rem;border-inline-end:1px solid var(--line)}
.pf li:last-child{border:0;margin:0;padding-inline-end:0}
.pf b{display:flex;align-items:baseline;gap:.35rem;font:var(--fw-num) var(--fs-pf)/1.1 var(--f-num);color:var(--ink);letter-spacing:-.01em}
.pf b small{font:400 var(--fs-small)/1 var(--f-body);color:var(--muted)}
.pf b .st{font-size:.42em;letter-spacing:2px;color:var(--star)}
.pf li>span{display:block;margin-top:.3rem;font-size:var(--fs-small);color:var(--muted);line-height:1.5}
@media (max-width:1279.98px){.pf{grid-template-columns:repeat(var(--pfn,3),minmax(0,max-content))}.pf li{min-width:0;padding-inline-end:1rem;margin-inline-end:1rem}.pf li>span{overflow-wrap:anywhere}}
@media (max-width:639.98px){.pf{grid-template-columns:repeat(var(--pfn,3),minmax(0,1fr))}.pf li{padding-inline-end:.75rem;margin-inline-end:.75rem}.pf b{font-size:calc(var(--fs-pf) * .8)}}
.chip,.chips2 li{display:inline-flex;align-items:center;gap:.45rem;padding:.35rem .85rem;border:1px solid var(--line-2);border-radius:var(--r-sm);font-size:var(--fs-small);color:var(--ink-2);background:transparent}
.chips2{display:flex;flex-wrap:wrap;gap:.5rem;margin:0;padding:0;list-style:none;justify-content:var(--jc,flex-start)}
.chips2 .ic{color:var(--brand-text)}
.pay{display:flex;flex-wrap:wrap;align-items:center;gap:.5rem .75rem;font-size:var(--fs-small);color:var(--ink-2)}
.pay .lbl{display:inline-flex;align-items:center;gap:.4rem;font-weight:600;color:var(--ink)}.pay .lbl .ic{color:var(--brand-text)}
.pay ul{display:flex;flex-wrap:wrap;gap:.4rem;margin:0;padding:0;list-style:none}
.pay li{padding:.3rem .7rem;border:1px solid var(--line-2);border-radius:var(--r-sm);line-height:1.4;white-space:nowrap}
.dn-1{--dn:1}.dn-2{--dn:2}.dn-3{--dn:3}.dn-4{--dn:4}.pfn-1{--pfn:1}.pfn-2{--pfn:2}.pfn-3{--pfn:3}.pfn-4{--pfn:4}.stn-2{--stn:2}.stn-3{--stn:3}.stn-4{--stn:4}.stn-5{--stn:5}.stn-6{--stn:6}
.brn-1{--brn:1}.brn-2{--brn:2}.brn-3{--brn:3}.ban-1{--ban:1}.ban-2{--ban:2}.ban-3{--ban:3}.dkn-2{--dkn:2}.dkn-1{--dkn:1}
[dir=ltr] .flip-l{transform:scaleX(-1)}
.has-cover>.in>.rw:first-child{position:absolute;inset:0;z-index:0;display:block}
.has-cover>.in{position:static}
.has-cover>.in>.rw:first-child .cl{height:100%}
.has-cover>.in>.rw:first-child .e-image{position:absolute;inset:0;height:100%;border-radius:0}
.has-cover>.in>.rw:first-child .e-image img,.has-cover>.in>.rw:first-child .e-image .plate{position:absolute;inset:0;height:100%}
.has-cover>.in>.rw:not(:first-child){position:relative;z-index:1}
.has-cover>.in>.rw:nth-child(2){margin-top:0}
.has-cover{overflow:hidden;isolation:isolate}
[dir=ltr] .e-image .ov{transform:scaleX(-1)}
.photo-credits{padding:.6rem 1rem 0;text-align:center;background:var(--ft-bg);color:var(--ft-muted);font-size:.75rem}
.photo-credits a{color:inherit}
.gal{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:1rem;margin:0;padding:0;list-style:none}
.gal-it{margin:0}.gal-it img{display:block;width:100%;aspect-ratio:4/3;object-fit:cover;border-radius:var(--r-md);filter:var(--grade)}
.gal-it figcaption{margin-top:.4rem;color:var(--muted);font-size:var(--fs-small)}
@media (max-width:639.98px){.gal{grid-template-columns:repeat(2,minmax(0,1fr))}}
.qr2{display:inline-flex;flex-direction:column;align-items:center;gap:.5rem;padding:1rem;border-radius:var(--r-md);background:#fff;border:1px solid var(--line);color:#0f172a;text-decoration:none}
.qr2 img{width:var(--qsz,160px);height:var(--qsz,160px)}
.langs2{display:flex;gap:.4rem;flex-wrap:wrap;justify-content:var(--jc,flex-start)}
.langs2 a{padding:.35rem .8rem;border:1px solid var(--line-2);border-radius:var(--r-sm);color:inherit;text-decoration:none}
.e-code iframe{display:block;width:100%;height:160px;border:0;background:transparent}
.ft-sunken{--ft-bg:var(--sunken);--ft-ink:var(--ink);--ft-ink-2:var(--ink-2);--ft-muted:var(--muted);--ft-line:var(--line)}

/* ---------------------------------------------------------------- art plates (empty image slots) */
.plate{position:relative;display:block;width:100%;height:100%;min-height:100%;overflow:hidden;background:var(--plate-bg)}
.plate svg{position:absolute;inset:0;width:100%;height:100%}
.plate .s1{fill:none;stroke:var(--plate-ink);stroke-width:1;vector-effect:non-scaling-stroke}
.plate .s2{fill:none;stroke:var(--plate-ink-2);stroke-width:1;vector-effect:non-scaling-stroke}
.plate .f1{fill:var(--plate-fill)}
.plate .f2{fill:var(--plate-ink)}
.pl-grid,.pl-rings{background:var(--plate-bg)}
.pl-grid::before{content:"";position:absolute;inset:0;background-image:linear-gradient(var(--plate-grid) 1px,transparent 1px),linear-gradient(90deg,var(--plate-grid) 1px,transparent 1px);background-size:32px 32px;-webkit-mask-image:radial-gradient(80% 80% at 50% 40%,#000,transparent);mask-image:radial-gradient(80% 80% at 50% 40%,#000,transparent)}
.pl-grid::after{content:"";position:absolute;inset:0;background:radial-gradient(60% 60% at 85% 15%,var(--plate-mesh),transparent 70%),radial-gradient(50% 50% at 10% 90%,var(--plate-mesh-2),transparent 70%)}
.pl-mono{display:grid;place-items:center;background:radial-gradient(120% 80% at 80% 0%,rgb(255 255 255/.35),transparent 60%),repeating-linear-gradient(135deg,var(--plate-hatch) 0 1px,transparent 1px 14px),var(--plate-bg)}
.pl-mono .ltr-big{position:relative;font:var(--fw-display) clamp(6rem,14vw,12rem)/1 var(--f-head);color:var(--plate-letter);transform:translateY(-6%)}
.pl-mono.sm .ltr-big{font-size:1.6rem;transform:none}
/* Letter plate standing in for a doctor's portrait: the monogram scales with the plate (not the viewport), an inset
   hairline frames it, and the plate is squarer than a portrait (no tall empty panel on tablets or in the spotlight). */
.ph .pl-mono{container-type:inline-size}
.ph .pl-mono .ltr-big{font-size:clamp(2.75rem,34cqi,7.5rem);transform:translateY(-4%)}
.ph .pl-mono::after{content:"";position:absolute;inset:.7rem;border:1px solid color-mix(in srgb,var(--plate-letter) 20%,transparent);border-radius:max(0px,calc(var(--r-lg) - .55rem));pointer-events:none}
.dr-card .ph:has(.pl-mono){aspect-ratio:var(--dr-ar-mono,1/1)}
.dr-spot .ph:has(.pl-mono){aspect-ratio:1/1;max-height:32rem}
@media (min-width:640px) and (max-width:1023.98px){.dr-card .ph:has(.pl-mono){aspect-ratio:4/3}.dr-spot .ph:has(.pl-mono){max-width:20rem}}
.pl-grain{background:radial-gradient(70% 60% at 75% 20%,var(--plate-mesh),transparent 70%),radial-gradient(60% 60% at 10% 100%,var(--plate-mesh-2),transparent 70%),var(--plate-bg)}
.pl-grain::after{content:"";position:absolute;inset:0;opacity:.22;mix-blend-mode:overlay;background-image:var(--grain-img);background-size:160px}
.pl-stripe{background:var(--plate-bg)}
.pl-stripe .ltr-big{position:absolute;inset-inline-end:6%;bottom:2%;font:900 clamp(5rem,12vw,10rem)/1 var(--f-num);color:var(--plate-letter);letter-spacing:-.04em}.pl-stripe .ltr-big.n5{font-size:clamp(3.2rem,8vw,7rem)}.pl-stripe .ltr-big.n7{font-size:clamp(2.4rem,6vw,5.2rem)}
.ba-empty .plate{position:absolute;inset:0}
.pl-frame{background:var(--sunken,var(--plate-bg))}.pl-frame::before{content:"";position:absolute;inset:.75rem;border:1px solid var(--line-2);border-radius:var(--r-sm)}
.pl-frame .s1{stroke:var(--muted);stroke-width:1.5}.pl-frame .lbl{position:absolute;inset-block-start:1.35rem;inset-inline-start:1.5rem;font:var(--fw-label) var(--fs-small)/1.2 var(--f-label);color:var(--muted)}
.pl-arch{background:var(--plate-bg)}
.e-image .chip-ph{position:absolute;inset-inline-start:.75rem;top:.75rem;z-index:3}

/* ---------------------------------------------------------------- header */
.sc-hdr,.sc-ftr{padding-block:0}
.sc-hdr>.in,.sc-ftr>.in{width:100%}
.sc-hdr .rw,.sc-ftr .rw{display:block}
.util{background:var(--band);color:var(--band-ink-2);font-size:calc(var(--fs-small) * .95)}
.util .wrap{display:flex;align-items:center;gap:1.5rem;min-height:2.4rem}
.util span,.util a{display:inline-flex;align-items:center;gap:.4rem;color:inherit;text-decoration:none}
.util .end{margin-inline-start:auto;display:flex;gap:1.25rem}
.util .langs a{min-height:2.4rem;padding-block:0;color:inherit;font-size:inherit}
@media (max-width:820px){.util{display:none}}
.top{position:relative;z-index:30;background:var(--hd-bg);border-bottom:1px solid var(--line)}
/* The frosted glass sits on a pseudo-element: a backdrop-filter on .top itself would make the header the containing
   block of the fixed phone menu sheet (it opened as a 60 px strip). Nothing above the sheet may carry backdrop-filter,
   filter or transform. */
.top{isolation:isolate}
.sticky .top::before,.top.is-sticky::before{content:"";position:absolute;inset:0;z-index:-1;pointer-events:none;-webkit-backdrop-filter:saturate(1.4) blur(12px);backdrop-filter:saturate(1.4) blur(12px)}
.top-in{display:flex;align-items:center;gap:2.25rem;min-height:var(--hd-h)}
.brand{display:flex;align-items:center;gap:.65rem;min-width:0;flex:0 1 auto;color:var(--ink);text-decoration:none}
.brand-name{min-width:0;overflow-wrap:anywhere;text-wrap:balance;font:var(--fw-brand) var(--fs-brand)/1.25 var(--f-head)}
.brand-sub{font:italic 400 var(--fs-small)/1 var(--f-latin);color:var(--muted);white-space:nowrap}
.brand img{width:2.4rem;height:2.4rem;object-fit:contain;border-radius:var(--r-sm)}
.brand .mk{display:grid;place-items:center;flex:none;width:2.15rem;height:2.15rem;border-radius:var(--r-sm);background:var(--brand);color:var(--brand-ink);font:600 1.05rem/1 var(--f-head)}
.nav{display:none;gap:1.85rem;min-width:0}
.nav a{position:relative;color:var(--ink-2);text-decoration:none;font-size:var(--fs-nav);white-space:nowrap;padding-block:.35rem}
.nav a:hover,.nav a[aria-current]{color:var(--ink)}
.nav a[aria-current]{box-shadow:inset 0 -1px var(--ink)}
/* Fix round 3 (P2-22): the current page in the phone sheet; small print never under 12.5 px (P2-18). */
.sheet nav a[aria-current]{color:var(--brand-text);font-weight:600;text-decoration:underline;text-decoration-thickness:1px;text-underline-offset:.3em}
.stars{font-size:max(1em,12.5px)}
form label small,.fld small,.e-form label small{font-size:max(.8em,12.5px)}
.top-end{display:flex;align-items:center;gap:.6rem;margin-inline-start:auto;flex:none}
.top-tel{display:none;align-items:center;gap:.45rem;color:var(--ink-2);text-decoration:none;font-size:var(--fs-nav);direction:ltr;font-variant-numeric:tabular-nums}
.top-tel .ic{color:var(--muted)}
.langs{display:flex;gap:.25rem}
.langs a{display:inline-flex;align-items:center;gap:.35rem;min-height:2.5rem;padding:.25rem .6rem;color:var(--ink-2);text-decoration:none;font-size:var(--fs-nav)}
.top .btn{min-height:calc(var(--btn-h) - 6px)}
.top .btn-wa{display:none}
.menu{position:static}
.menu summary{list-style:none;display:grid;place-items:center;width:2.75rem;height:2.75rem;border-radius:var(--r-btn);border:1px solid var(--line-2);cursor:pointer;color:var(--ink)}
.menu summary::-webkit-details-marker{display:none}
.menu .sheet{position:fixed;inset:0;z-index:70;display:flex;flex-direction:column;gap:2rem;height:100vh;height:100dvh;padding:1.25rem var(--gut) calc(2rem + env(safe-area-inset-bottom));background:var(--bg);overflow-y:auto;overscroll-behavior:contain;-webkit-overflow-scrolling:touch}
.menu .sheet-top{display:flex;align-items:center;justify-content:space-between;min-height:3rem}
.menu .sheet nav{display:grid}
.menu .sheet nav a{padding:.9rem 0;border-bottom:1px solid var(--line);color:var(--ink);text-decoration:none;font:var(--fw-h2) var(--fs-h3)/1.3 var(--f-head)}
.menu .sheet .sheet-end{margin-top:auto;display:grid;gap:.6rem}
.menu .close{display:grid;place-items:center;width:2.75rem;height:2.75rem;border-radius:50%;border:1px solid var(--line-2);color:var(--ink)}
.menu .sheet-info{color:var(--muted);font-size:var(--fs-small)}
@media (min-width:821px){.top-tel{display:inline-flex}}@media (min-width:640px){.top .btn-wa{display:inline-flex}}
@media (min-width:1140px){.nav{display:flex}.menu{display:none}}
@media (max-width:820px){.top:not(.no-menu) .top-end>.langs{display:none}.top-in{gap:.75rem;min-height:calc(var(--hd-h) - 16px)}.brand-sub{display:none}.top .top-end .btn-p{padding-inline:1.05em}}
.ov-cover .hd-overlay .top{position:absolute;inset-inline:0;top:0;background:transparent;border-color:transparent}
.hd-centered .top-in{justify-content:space-between}

/* ---------------------------------------------------------------- section heads inside widgets */
.w{min-width:0}
.w .head{display:grid;gap:.75rem;max-width:44rem;margin-bottom:clamp(1.5rem,3vw,2.5rem)}
.w .head .intro{color:var(--ink-2)}
.w .head.split{grid-template-columns:minmax(0,1.1fr) minmax(0,.9fr);max-width:none;align-items:end;gap:2rem 4rem}
@media (max-width:820px){.w .head.split{grid-template-columns:minmax(0,1fr)}}

/* ---------------------------------------------------------------- services */
.sv-list{list-style:none;margin:0;padding:0;border-top:1px solid var(--rule-strong)}
.sv-list li{border-bottom:1px solid var(--line)}
.sv-row{display:grid;grid-template-columns:3.25rem minmax(0,1fr) auto 2.5rem;gap:1.25rem;align-items:center;padding:1.55rem 0;color:inherit;text-decoration:none}
.sv-row .n{font:400 var(--fs-small)/1 var(--f-latin);color:var(--muted);font-variant-numeric:lining-nums}
.sv-row h3{font-size:var(--fs-h3)}
.sv-row h3 .tag{margin-inline-start:.5rem;vertical-align:middle}
.sv-row p{margin:.15rem 0 0;font-size:var(--fs-small);color:var(--muted)}
.price,.price-ask{text-align:end;font-size:var(--fs-small);color:var(--muted);line-height:1.5;white-space:nowrap}
.price b{display:block;font:var(--fw-price) var(--fs-price)/1.3 var(--f-num);color:var(--ink)}
.price .old{color:var(--price-old);text-decoration:line-through;font-size:var(--fs-small)}
span.ask{font-size:var(--fs-small);color:var(--brand-text);text-decoration:underline;text-underline-offset:.25em}
.go-c{display:grid;place-items:center;width:2.5rem;height:2.5rem;border-radius:50%;border:1px solid var(--line-2);color:var(--ink);transition:background-color var(--dur),color var(--dur),border-color var(--dur)}
.go-c .ic{width:1.05rem;height:1.05rem}
a.sv-row:hover .go-c,.sv-tile:hover .go-c{background:var(--ink);border-color:var(--ink);color:var(--bg)}
.tag{display:inline-block;padding:.1rem .6rem;border-radius:999px;background:var(--brand-soft);color:var(--brand-text);font:500 .75rem/1.6 var(--f-body)}
@media (max-width:639.98px){.sv-row{grid-template-columns:2.1rem minmax(0,1fr) 2.1rem;gap:.75rem;padding:1.2rem 0}.sv-row .price,.sv-row .price-ask{grid-column:2;text-align:start}.sv-row .price b{display:inline;margin-inline-end:.4rem}.sv-row .go-c{grid-row:1;grid-column:3;width:2.1rem;height:2.1rem}}
.sv-bento{display:grid;grid-template-columns:minmax(0,1.25fr) repeat(2,minmax(0,1fr));gap:1rem;margin:0;padding:0;list-style:none}
.sv-bento.n1{grid-template-columns:minmax(0,1fr)}
.sv-bento.n2{grid-template-columns:minmax(0,1.25fr) minmax(0,1fr)}
.sv-tile{position:relative;display:flex;flex-direction:column;gap:.35rem;height:100%;padding:1.5rem;background:var(--surface);border:1px solid var(--line);border-radius:var(--r-md);color:inherit;text-decoration:none;overflow:hidden;transition:border-color var(--dur) var(--ease)}
.sv-tile:hover{border-color:var(--line-2)}
.sv-tile .ti{display:inline-grid;place-items:center;width:2.75rem;height:2.75rem;margin-bottom:.6rem;border-radius:var(--r-sm);background:var(--sunken);color:var(--brand-text)}
.sv-tile .ti .ic{width:1.4rem;height:1.4rem}
.sv-tile h3{font-size:var(--fs-h3)}
.sv-tile p{margin:0;font-size:var(--fs-small);color:var(--muted)}
.sv-tile .pr{display:flex;align-items:center;justify-content:space-between;gap:1rem;margin-top:auto;padding-top:1rem}
.sv-tile .pr .price{text-align:start}
.sv-tile .pr .price b{display:inline;margin-inline-start:.35rem}
.sv-bento>li.feat{grid-row:span 2}
.sv-bento .feat .sv-tile{background:var(--band);border-color:var(--band);color:var(--band-ink);padding:2rem;--ink:var(--band-ink);--muted:var(--band-muted);--line-2:var(--band-line-2)}
.sv-bento .feat .sv-tile h3{font-size:calc(var(--fs-h3) * 1.45);color:var(--band-ink)}
.sv-bento .feat .sv-tile p{font-size:var(--fs-body);color:var(--band-muted);max-width:24em}
.sv-bento .feat .ti{background:rgb(255 255 255/.08);color:var(--band-ink)}
.sv-bento .feat .price b{font-size:calc(var(--fs-price) * 1.3);color:var(--band-ink)}
.sv-bento .feat .go-c{background:var(--band-ink);color:var(--band);border-color:var(--band-ink)}
.sv-bento .feat .chips2{margin-top:1rem}
.sv-bento .feat .chips2 li{border-color:var(--band-line-2);color:var(--band-ink-2)}
.sv-bento .feat .ring{position:absolute;width:20rem;height:20rem;border-radius:50%;inset-inline-start:-5.5rem;bottom:-9rem;border:1px solid rgb(255 255 255/.08);box-shadow:0 0 0 2.5rem rgb(255 255 255/.02),0 0 0 5rem rgb(255 255 255/.015);pointer-events:none}
@media (max-width:820px){.sv-bento,.sv-bento.n2{grid-template-columns:repeat(2,minmax(0,1fr))}.sv-bento>li.feat{grid-column:1/-1;grid-row:auto}}
@media (max-width:639.98px){.sv-tile{padding:1.1rem}.sv-tile .pr{flex-direction:column;align-items:flex-start}.sv-tile .go-c{display:none}}
.sv-cards{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:1.1rem;margin:0;padding:0;list-style:none}
.sv-card{position:relative;display:flex;flex-direction:column;min-height:26rem;height:100%;padding:1.85rem;border-radius:var(--r-md);background:var(--surface);border:1px solid var(--line);overflow:hidden;color:inherit;text-decoration:none}
.sv-card .no{position:absolute;inset-inline-end:1.4rem;top:1.4rem;font:400 7.5rem/.8 var(--f-num);color:var(--ghost)}
.sv-card .ti{display:grid;place-items:center;width:3.25rem;height:3.25rem;border-radius:50%;border:1px solid var(--line-2);color:var(--brand-text)}
.sv-card h3{margin-top:auto;font-size:calc(var(--fs-h3) * 1.15)}
.sv-card p{margin:.5rem 0 0;font-size:var(--fs-small);color:var(--ink-2)}
.sv-card .pr{display:flex;align-items:center;justify-content:space-between;margin-top:1.5rem;padding-top:1.1rem;border-top:1px solid var(--line);font-size:var(--fs-small);color:var(--muted)}
.sv-card .pr b{font:var(--fw-num) calc(var(--fs-price) * 1.5)/1 var(--f-num);color:var(--ink)}
.sv-card .pr em{font-style:normal;color:var(--brand-text);font-size:var(--fs-small)}
.sv-card.feat{border-color:var(--feat-line)}
.sv-card.feat::before{content:"";position:absolute;width:26rem;height:26rem;border-radius:50%;inset-inline-start:-10rem;top:-11rem;background:var(--glow);pointer-events:none}
.sv-chips{display:flex;flex-wrap:wrap;gap:.6rem;margin:0;padding:0;list-style:none}
.sv-chips li>a,.sv-chips li>span{display:inline-flex;align-items:center;gap:.6rem;padding:.6rem 1.05rem;border:1px solid var(--line-2);border-radius:var(--r-sm);color:var(--ink);text-decoration:none}
.sv-chips .price{display:inline;font-size:var(--fs-small)}
.sv-tabs .tl{display:flex;flex-wrap:wrap;gap:.5rem;margin-bottom:1.25rem}

/* ---------------------------------------------------------------- doctors */
.dr-grid{display:grid;grid-template-columns:repeat(var(--dn,3),minmax(0,1fr));gap:1.75rem;margin:0;padding:0;list-style:none}
.dr-card{display:flex;flex-direction:column;color:inherit}
.dr-card .ph{position:relative;aspect-ratio:var(--dr-ar,4/5);border-radius:var(--r-lg);overflow:hidden;background:var(--sunken)}
.dr-card .ph img{width:100%;height:100%;object-fit:cover;filter:var(--portrait)}
.dr-card .ph .chip{position:absolute;inset-inline-start:.85rem;bottom:.85rem;z-index:2;background:var(--glass);-webkit-backdrop-filter:blur(6px);backdrop-filter:blur(6px);border-color:transparent;color:var(--ink);font-size:.8rem}
.dr-card h3{margin-top:1.1rem;font-size:var(--fs-h3)}
.dr-card .role{color:var(--ink-2);font-size:var(--fs-small)}
.dr-card .cred{margin-top:.55rem;padding-top:.6rem;border-top:1px solid var(--line);font-size:calc(var(--fs-small) * .95);color:var(--muted)}
.dr-card .act{margin-top:.85rem}
.dr-rows{display:grid;grid-template-columns:repeat(var(--dn,3),minmax(0,1fr));gap:1rem;margin:0;padding:0;list-style:none}
.dr-row{display:flex;flex-direction:column;height:100%;padding:1.25rem;background:var(--surface);border:1px solid var(--line);border-radius:var(--r-md)}
.dr-row .top2{display:flex;gap:.9rem;align-items:center;padding-bottom:1rem;border-bottom:1px solid var(--line)}
.dr-row .av{flex:none;width:3.75rem;height:3.75rem;border-radius:var(--r-sm);overflow:hidden}
.dr-row .av img{width:100%;height:100%;object-fit:cover}
.dr-row .av .plate{display:grid;place-items:center}
.dr-row h3{font-size:calc(var(--fs-h3) * .95)}
.dr-row .role{font-size:var(--fs-small);color:var(--muted);line-height:1.5}
.dr-row .meta{display:flex;flex-wrap:wrap;gap:.35rem 1rem;padding:.8rem 0;font-size:var(--fs-small);color:var(--ink-2)}
.dr-row .meta span{display:inline-flex;align-items:center;gap:.35rem}
.dr-row .meta .ic{color:var(--muted);width:1rem;height:1rem}
.dr-row .bk{display:flex;align-items:center;justify-content:space-between;gap:1rem;margin-top:auto;padding-top:.9rem;border-top:1px solid var(--line)}
.dr-row .bk small{display:block;color:var(--muted);font-size:.78rem}
.dr-row .bk b{color:var(--ok);font-weight:600;font-size:var(--fs-small)}
.dr-spot{display:grid;grid-template-columns:minmax(0,.9fr) minmax(0,1.1fr);gap:clamp(2rem,6vw,4.5rem);align-items:center}
.dr-spot .ph{position:relative;aspect-ratio:4/5;border-radius:var(--r-lg);overflow:hidden;background:var(--sunken)}
.dr-spot .ph img{width:100%;height:100%;object-fit:cover;filter:var(--portrait)}
.dr-spot .ph:has(.sig)::after{content:"";position:absolute;inset:0;background:linear-gradient(0deg,rgb(0 0 0/.45),transparent 40%);pointer-events:none}
.dr-spot .sig{position:absolute;inset-inline-start:1.5rem;bottom:1.35rem;z-index:2;font:italic 400 1.9rem/1 var(--f-latin);color:#fff}
.dr-spot .who{margin-top:2rem}
.dr-spot .who h3{display:block;font:var(--fw-h3) calc(var(--fs-h3) * .95)/1.3 var(--f-head);color:var(--ink)}
.dr-spot .who span{color:var(--muted);font-size:var(--fs-small)}
.dr-spot .creds{margin-top:2rem}
@media (max-width:820px){.dr-spot{grid-template-columns:minmax(0,1fr);gap:2.5rem}.dr-spot .ph{max-width:26rem;max-height:70vh}.dr-spot .e-quote blockquote::before{height:auto;margin-bottom:.1em;line-height:.8}}
.snap{display:grid;grid-auto-flow:column;grid-auto-columns:calc((100% - (var(--dn,3) - 1) * 1.5rem) / var(--dn,3));gap:1.5rem;overflow-x:auto;scroll-snap-type:x mandatory;scrollbar-width:none;margin:0;padding:0;list-style:none}
.snap::-webkit-scrollbar{display:none}
.snap>li{scroll-snap-align:start}
.snap-nav{display:flex;gap:.5rem}
.snap-nav button{display:grid;place-items:center;width:2.75rem;height:2.75rem;border-radius:50%;border:1px solid var(--line-2);background:none;color:var(--ink);cursor:pointer}
.snap-nav{display:none}.js .snap-nav{display:flex}
/* Doctors on a tablet: 821–1023 keeps three or four across (cards stay a sensible height); 640–820 two across, or a
   snap row showing two and a bit; phones one and a bit. */
@media (max-width:820px){.dr-grid:not(.dn-1),.dr-rows:not(.dn-1){grid-template-columns:repeat(2,minmax(0,1fr))}}
@media (min-width:821px) and (max-width:1023.98px){.dr-grid.dn-4,.dr-rows.dn-4{gap:1rem}}
/* One doctor: one full-width card in its column at every width (a 4/5 portrait no wider than a reading column). */
.dr-grid.dn-1,.dr-rows.dn-1{grid-template-columns:minmax(0,1fr)}.dr-grid.dn-1>li{max-width:30rem}
@media (max-width:820px){.dr-text.snap-m,.dr-grid.snap-m,.dr-rows.snap-m,.sv-cards.snap-m,.snap{display:grid;grid-auto-flow:column;grid-auto-columns:80%;grid-template-columns:none;overflow-x:auto;scroll-snap-type:x mandatory;gap:1rem;margin-inline:calc(var(--gut) * -1);padding-inline:var(--gut);scroll-padding-inline:var(--gut);scrollbar-width:none}.dr-text.snap-m>li,.dr-grid.snap-m>li,.dr-rows.snap-m>li,.sv-cards.snap-m>li{scroll-snap-align:start}.sv-cards{grid-template-columns:minmax(0,1fr)}}
@media (min-width:640px) and (max-width:820px){.dr-text.snap-m,.dr-grid.snap-m,.dr-rows.snap-m,.sv-cards.snap-m,.snap{grid-auto-columns:44%}}

/* ---------------------------------------------------------------- booking and forms */
.fm{position:relative;padding:clamp(1.25rem,3vw,1.75rem);background:var(--surface);border:1px solid var(--line);border-radius:var(--r-md);box-shadow:var(--el-card);color:var(--ink)}
.fm .head{margin-bottom:1.1rem}
.fm .head h2,.fm .head h3{font-size:calc(var(--fs-h3) * 1.05)}
.fm .head .intro{font-size:var(--fs-small);color:var(--muted)}
.fm.plain{box-shadow:none;background:transparent;border:0;padding:0}
.f-grid{display:grid;gap:.75rem;grid-template-columns:minmax(0,1fr)}
@media (min-width:640px){.fm.wide .f-grid{grid-template-columns:repeat(2,minmax(0,1fr))}.fm.wide .fld.wide{grid-column:1/-1}}
.fld label{display:block;margin-bottom:.3rem;font-size:var(--fs-small);color:var(--ink-2)}
.fld small{color:var(--muted)}
input,select,textarea{width:100%;min-height:3.25rem;padding:.7rem .9rem;font:inherit;font-size:16px;color:var(--ink);background:var(--field-bg);border:1px solid var(--line-2);border-radius:var(--r-field)}
textarea{min-height:5.5rem;resize:vertical}
input:focus,select:focus,textarea:focus{outline:none;border-color:var(--focus);box-shadow:0 0 0 2px var(--focus)}
[aria-invalid=true]{border-color:var(--err)}
.f-err{display:block;margin-top:.3rem;color:var(--err);font-size:var(--fs-small)}
.hp{position:absolute;inset-inline-start:-10000px;width:1px;height:1px;overflow:hidden}
.ts-box:not(:empty){margin-top:1rem}
.consent{margin:.9rem 0;font-size:.8rem;color:var(--muted)}
.f-msg{margin:.75rem 0 0;font-weight:500}
.f-msg:empty{display:none}
.f-msg.ok{color:var(--ok)}.f-msg.err{color:var(--err)}
.f-closed p{font-weight:500;margin-bottom:1rem}
.f-alt{margin:.9rem 0 0;text-align:center;font-size:var(--fs-small);color:var(--muted)}
.f-alt a{color:var(--wa-text);font-weight:600;text-decoration:none}
.bk-steps{display:grid;gap:1.1rem}
.bk-step{margin:0;padding:0;border:0;min-width:0}
.bk-step legend{padding:0;margin-bottom:.5rem;font-size:var(--fs-small);color:var(--ink-2)}
.chips{display:flex;flex-wrap:wrap;gap:.5rem}
.chip-r,.bk-app .chip{position:relative;display:inline-flex;flex-direction:column;justify-content:center;min-height:2.75rem;padding:.4rem .9rem;border:1px solid var(--line-2);border-radius:var(--r-field);background:var(--field-bg);cursor:pointer;line-height:1.3;text-align:center}
.chip-r input,.bk-app .chip input{position:absolute;inset:0;width:100%;height:100%;min-height:0;margin:0;opacity:0;cursor:pointer}
.chip-r small,.bk-app .chip small{color:var(--muted);font-size:.78rem}
.chip-r:has(input:checked),.bk-app .chip:has(input:checked){border-color:var(--ink);background:var(--ink);color:var(--bg)}
.chip-r:has(input:checked) small,.bk-app .chip:has(input:checked) small{color:inherit;opacity:.75}
.chip-r:has(input:focus-visible),.bk-app .chip:has(input:focus-visible){outline:2px solid var(--focus);outline-offset:2px}
.chip-r:has(input:disabled),.bk-app .chip:has(input:disabled){color:var(--muted);text-decoration:line-through;cursor:not-allowed}
.chip-t{font-weight:500}
/* Spec 026 gaps: the compact booking card (clinical hero) — selects side by side, a strip of day chips (weekday over the
   date), a grid of times; the owner's rating rides the card's top edge. */
.bk-compact{position:relative}
.bk-compact .bk-steps{grid-template-columns:repeat(2,minmax(0,1fr));gap:.9rem}
.bk-compact .bk-step{grid-column:1/-1}
.bk-compact .bk-sel{grid-column:auto;display:grid;gap:.35rem}
.bk-compact .bk-sel label{font-size:var(--fs-small);color:var(--ink-2)}
.bk-compact .bk-sel:only-of-type,.bk-compact .bk-sel:nth-last-of-type(1):nth-of-type(odd){grid-column:1/-1}
.chips.days{flex-wrap:nowrap;overflow-x:auto;scroll-snap-type:x mandatory;scrollbar-width:none;padding-bottom:.15rem}
.chips.days::-webkit-scrollbar{display:none}
.bk-app .chips.days .chip{flex:0 0 auto;min-width:4.1rem;padding:.55rem .5rem;scroll-snap-align:start;flex-direction:column-reverse;gap:.1rem}
.bk-app .chips.days .chip-t{font:var(--fw-num) 1.3rem/1.1 var(--f-num);font-variant-numeric:tabular-nums}
.bk-app .chips.days .chip small{font-size:.72rem;white-space:nowrap}
.chips.times{display:grid;grid-auto-flow:column;grid-template-rows:repeat(2,auto);grid-auto-columns:minmax(5.4rem,max-content);overflow-x:auto;scroll-snap-type:x mandatory;scrollbar-width:none;padding-bottom:.15rem}
.chips.times::-webkit-scrollbar{display:none}
.bk-app .chips.times .chip{min-height:2.75rem;padding:.35rem .6rem;scroll-snap-align:start}
.bk-rate{position:absolute;top:0;inset-inline-end:1.5rem;transform:translateY(-50%);display:inline-flex;align-items:center;gap:.4rem;margin:0;padding:.45rem .85rem;background:var(--surface);border:1px solid var(--line);border-radius:var(--r-sm);box-shadow:var(--el-float);font-size:.8rem;color:var(--ink-2);white-space:nowrap}
.bk-rate b{font:var(--fw-num) 1rem/1 var(--f-num);color:var(--ink)}
.bk-rate .stars{color:var(--star)}
@media (max-width:639.98px){.bk-compact .bk-steps{grid-template-columns:minmax(0,1fr);gap:.8rem}
.bk-compact .bk-sel select{min-height:2.9rem}.bk-rate{inset-inline-end:1rem}}
.bk-link{margin-top:1rem;padding:0;border:0;background:none;color:var(--brand-text);font:inherit;text-decoration:underline;text-underline-offset:.2em;cursor:pointer}
.bk-done h3{font-size:var(--fs-h3)}
.bk-sum{display:grid;margin:1rem 0;border-top:1px solid var(--line)}
.bk-sum div{display:flex;flex-wrap:wrap;gap:.25rem 1rem;padding:.6rem 0;border-bottom:1px solid var(--line)}
.bk-sum dt{color:var(--muted);min-width:7rem}.bk-sum dd{margin:0}
.bk-fee{margin:.75rem 0;padding:.7rem .9rem;border-radius:var(--r-sm);background:var(--sunken);font-size:var(--fs-small)}
.fm-wa{display:grid;gap:.75rem}

/* ---------------------------------------------------------------- offers and prices */
.of-card{position:relative;display:grid;grid-template-columns:minmax(0,1.1fr) minmax(0,.9fr);gap:clamp(1.5rem,4vw,3rem);align-items:center;padding:clamp(1.5rem,4vw,3rem);border:1px solid var(--line);border-radius:var(--r-md);background:var(--surface);overflow:hidden}
.of-card.no-media{grid-template-columns:minmax(0,1fr)}
.of-card .media{position:relative;aspect-ratio:4/3;border-radius:var(--r-lg);overflow:hidden}
.of-card h2,.of-card h3{font-size:calc(var(--fs-h3) * 1.35)}.of-card.no-media{padding:clamp(1.25rem,3vw,2rem)}.of-card.no-media .sticker{position:static;display:inline-grid;justify-self:start;align-self:start;width:max-content;max-width:100%;min-width:0;height:auto;margin-bottom:.75rem;padding:.35rem .8rem;border-radius:8px}
.of-card .body{color:var(--ink-2);margin-top:.75rem}
.of-price{display:flex;flex-wrap:wrap;align-items:baseline;gap:.35rem 1rem;margin-top:1.5rem}
.of-price .from{flex-basis:100%;font-size:var(--fs-small);color:var(--muted)}
.of-price b{font:var(--fw-num) var(--fs-offer)/1 var(--f-num);color:var(--ink);letter-spacing:-.02em}
.of-price s{color:var(--price-old);font-size:var(--fs-lead)}
.of-inst{margin:.6rem 0 0;color:var(--ink-2)}
.of-inst b{color:var(--ink);font-weight:600}
.of-until{display:inline-flex;align-items:center;gap:.45rem;margin-top:1rem;font-size:var(--fs-small);color:var(--muted)}
.sticker{position:absolute;z-index:3;inset-inline-end:1.25rem;top:1.25rem;display:grid;place-items:center;min-width:4.5rem;height:4.5rem;padding:0 .75rem;border-radius:50%;background:var(--accent);color:var(--accent-ink);font:900 1.15rem/1 var(--f-num);transform:rotate(-4deg)}
.of-card .note{margin-top:1rem;font-size:var(--fs-small);color:var(--muted)}
.of-card .actions{margin-top:1.75rem}
@media (max-width:820px){.of-card{grid-template-columns:minmax(0,1fr)}.of-card .media{order:-1}}
/* Container-driven: an offer card narrower than ~720 px (a column, a tablet) stacks photo then text, and the price
   scales to its column so «16,000» never runs under the photo. */
.w-offer{container-type:inline-size}
@container (max-width:45rem){.of-card{grid-template-columns:minmax(0,1fr)}.of-card .media{order:-1}}
@container (min-width:30rem) and (max-width:45rem){.of-card .media{aspect-ratio:16/9}}
.w-offer .of-price b{font-size:min(var(--fs-offer),16cqi)}
/* Fix round 2 (P0-1): the landing hero's price block — «يبدأ من X ج.م», the owner's offer lines, two actions. */
.of-hero{display:grid;gap:1rem;margin-top:1.25rem}
.of-money{position:relative;display:grid;gap:.35rem;padding:1rem 1.15rem;border:1px solid var(--line);border-radius:var(--r-md);background:var(--surface);max-width:34rem}
.of-big{display:flex;flex-wrap:wrap;align-items:baseline;gap:.2rem .6rem;margin:0}
.of-big .from{font-size:var(--fs-small);color:var(--muted);flex-basis:100%}
.of-hero .amt{display:inline-flex;align-items:baseline;white-space:nowrap;unicode-bidi:isolate}
.of-big .amt b{font:var(--fw-num) clamp(2.2rem,8vw,3.4rem)/1 var(--f-num);color:var(--ink);letter-spacing:-.02em;font-variant-numeric:tabular-nums}
.of-hero .amt .cur{font-weight:600;color:var(--ink-2);font-size:1.05rem}
.of-big s{color:var(--price-old);font-size:var(--fs-lead)}
.of-svc{margin:0;color:var(--ink-2);font-weight:600}
.of-money.ask{gap:.6rem;border-style:solid;border-inline-start:3px solid var(--brand);border-radius:var(--r-sm)}
.of-ask{margin:0;display:grid;gap:.3rem}
.of-ask .k{font-size:var(--fs-small);color:var(--ink-2);font-weight:600;letter-spacing:.01em}
.of-ask .v{display:flex;flex-wrap:wrap;align-items:baseline;justify-content:space-between;gap:.25rem 1rem;font-family:var(--f-head);color:var(--ink)}
.of-ask .nm{font-weight:600;font-size:1.05rem}
.of-ask .amt b{font:var(--fw-num) 1.6rem/1 var(--f-num);color:var(--ink)}
.of-inc{margin:0;display:flex;gap:.5rem;align-items:flex-start;color:var(--ink);font-weight:600}
.of-inc .ic{flex:none;margin-top:.2rem;color:var(--brand-text)}
.of-hero .of-inst,.of-hero .of-until{margin:0}
.of-hero .actions{display:flex;flex-wrap:wrap;gap:.6rem}
.of-hero .actions .btn{flex:1 1 12rem}
.ed-own{justify-self:start;margin-top:.4rem;padding:.45rem .8rem;border:1px dashed var(--accent);border-radius:999px;background:transparent;color:var(--accent);font:600 .85rem/1.2 inherit;cursor:pointer}
/* Fix round 2: booking doctor rows (2+ doctors, full card) instead of a wall of chips. */
.chips.rows{display:grid;grid-template-columns:minmax(0,1fr);gap:.45rem}
.bk-app .chips.rows .chip{flex-direction:row;align-items:center;justify-content:space-between;gap:.75rem;width:100%;min-height:3rem;padding:.6rem .9rem;text-align:start}
.bk-app .chips.rows .chip-t{font-weight:600}
.bk-app .chips.rows .chip small{color:var(--muted);text-align:end}
.bk-app .chips.rows .chip:has(input:checked) small{color:inherit;opacity:.8}
/* Fix round 4 (CRITIQUE4 P1-8): the doctor rows go two across only when the booking card itself is wide enough —
   one row per doctor in a 5/7 column at 768, never names broken onto three lines. */
.bk-app{container-type:inline-size}
@container (min-width:36rem){.chips.rows{grid-template-columns:repeat(2,minmax(0,1fr))}}
.bk-app .chips.rows .chip-t{overflow-wrap:normal;word-break:keep-all}
/* The resting state: a three-step rail and one line on what the first choice unlocks. */
.bk-rail{display:flex;gap:.5rem 1.25rem;flex-wrap:wrap;margin:0 0 1.25rem;padding:0 0 1rem;list-style:none;border-bottom:1px solid var(--line);font-size:var(--fs-small);color:var(--muted)}
.bk-rail li{display:inline-flex;align-items:center;gap:.5rem}
.bk-rail b{display:inline-grid;place-items:center;width:1.6rem;height:1.6rem;border-radius:50%;border:1px solid var(--line-2);font:var(--fw-num) .8rem/1 var(--f-num);color:var(--ink-2)}
.bk-rail li.now{color:var(--ink);font-weight:600}.bk-rail li.now b{background:var(--ink);border-color:var(--ink);color:var(--bg)}
.bk-rail li.done b{border-color:var(--ink);color:var(--ink)}
.bk-hint{margin:1rem 0 0;padding:.8rem 1rem;border:1px dashed var(--line-2);border-radius:var(--r-sm);color:var(--ink-2);font-size:var(--fs-small)}
/* Booked: the floating WhatsApp prompt steps aside. */
.bk-booked .wa-fab{display:none}
.sv-more{margin-top:1rem;font-size:var(--fs-small)}
.sv-more a{display:inline-flex;align-items:center;min-height:44px}
.pt{list-style:none;margin:0;padding:0;border-top:1px solid var(--rule-strong)}
.pt li{display:grid;grid-template-columns:minmax(0,1fr) auto;gap:1rem;align-items:baseline;padding:1rem 0;border-bottom:1px solid var(--line)}
.pt .nm{font:var(--fw-h3) var(--fs-body)/1.5 var(--f-head)}
.pt .nt{display:block;font-size:var(--fs-small);color:var(--muted)}
.pay{display:flex;flex-wrap:wrap;gap:.5rem;margin-top:1.25rem}

/* ---------------------------------------------------------------- testimonials, before / after, stats */
.ts-g{display:grid;grid-template-columns:minmax(0,.8fr) repeat(3,minmax(0,1fr));gap:2rem;align-items:start}
.ts-g .score b{display:block;font:var(--fw-num) calc(var(--fs-num) * 1.25)/1 var(--f-num);color:var(--ink)}
.ts-g .score .stars{color:var(--star);letter-spacing:2px}
.ts-g .score small{display:block;margin-top:.4rem;color:var(--muted);font-size:var(--fs-small)}
.tst{margin:0;padding-top:1.25rem;border-top:1px solid var(--line)}
.tst blockquote{margin:0;color:var(--ink);font-size:var(--fs-body)}
.tst figcaption{margin-top:.85rem;font-size:var(--fs-small);color:var(--muted)}
.tst figcaption b{color:var(--ink);font-weight:500}
.tst figcaption .tr,.ts-1 figcaption .tr{display:block;margin-top:.15rem;color:var(--muted);font-size:var(--fs-small)}
.ts-1{max-width:46rem;margin:0;padding-inline-start:clamp(1rem,3vw,2rem);border-inline-start:2px solid var(--brand-text);text-align:start}
.ts-1 blockquote{margin:0;font:var(--fw-quote) calc(var(--fs-quote) * .9)/1.6 var(--f-head);color:var(--ink)}
.ts-1 figcaption{margin-top:1.25rem;font-size:var(--fs-small)}.ts-1 figcaption b{display:block;color:var(--ink);font-weight:600}
/* Cards: a card surface per quote, the quote mark, the name set apart (every theme; Warm softens the radius). */
.ts-list .tst{height:100%;padding:clamp(1.25rem,2.5vw,1.75rem);border:1px solid var(--line);border-radius:var(--r-md);background:var(--surface)}
.ts-list .tst blockquote::before{content:"\\201D";display:block;height:.55em;font:400 2.4em/1 var(--f-latin);color:var(--brand-text)}
.sf-sunken .ts-list .tst,.sf-soft .ts-list .tst{background:var(--bg)}
.ts-q{max-width:52rem}
.ts-q blockquote{margin:0;font:var(--fw-quote) var(--fs-quote)/1.55 var(--f-head);color:var(--ink)}
.ts-q blockquote::before{content:"\\201D";display:block;height:.6em;font:400 2.6em/1 var(--f-latin);color:var(--brand-text)}
.ts-q figcaption{margin-top:1.25rem;color:var(--muted)}
.ts-list{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:2rem;margin:0;padding:0;list-style:none}
@media (max-width:1023.98px){.ts-list{grid-template-columns:repeat(2,minmax(0,1fr))}}
@media (max-width:639.98px){.ts-g,.ts-list{grid-template-columns:minmax(0,1fr)}}
@media (max-width:820px){.ts-g{grid-template-columns:minmax(0,1fr)}}
.bas{display:grid;grid-template-columns:repeat(var(--ban,2),minmax(0,1fr));gap:1.5rem;margin:0;padding:0;list-style:none}
.ba{display:grid;grid-template-columns:1fr 1fr;gap:.5rem}
.ba figure{position:relative;margin:0;aspect-ratio:1/1;border-radius:var(--r-md);overflow:hidden;background:var(--sunken)}
.ba img{display:block;width:100%;height:100%;object-fit:cover}
.ba figcaption,.ba-sl .lb{position:absolute;inset-block-start:.6rem;inset-inline-start:.6rem;z-index:2;padding:.15rem .6rem;border-radius:var(--r-sm);background:var(--glass);color:var(--ink);font-size:.8rem}
.ba-cap{grid-column:1/-1;margin:.25rem 0 0;color:var(--muted);font-size:var(--fs-small)}
.ba-sl{position:relative;aspect-ratio:4/3;border-radius:var(--r-md);overflow:hidden;background:var(--sunken);--pos:50%}
.ba-sl img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.ba-sl .af{clip-path:inset(0 0 0 var(--pos))}
[dir=rtl] .ba-sl .af{clip-path:inset(0 var(--pos) 0 0)}
.ba-sl .bar{position:absolute;top:0;bottom:0;inset-inline-start:var(--pos);width:2px;margin-inline-start:-1px;background:#fff;pointer-events:none}
.ba-sl input{position:absolute;inset:0;z-index:3;width:100%;height:100%;margin:0;opacity:0;cursor:ew-resize}
.ba-sl .lb.r{inset-inline-start:auto;inset-inline-end:.6rem}
.ba-sl:has(input:focus-visible){outline:2px solid var(--focus);outline-offset:3px}
@media (max-width:820px){.bas{grid-template-columns:minmax(0,1fr)}}
.stt{display:grid;grid-template-columns:repeat(var(--stn,4),minmax(0,1fr));margin:0;padding:0;list-style:none;border-top:1px solid var(--line)}
.stt li{min-width:0;padding-top:1.5rem;padding-inline-start:1.75rem;border-inline-start:1px solid var(--line)}
.stt li:first-child{border:0;padding-inline-start:0}
.stt b{display:inline-flex;align-items:baseline;gap:.3rem;font:var(--fw-num) var(--fs-stat)/1 var(--f-num);font-size:min(var(--fs-stat),8cqi);color:var(--ink);letter-spacing:-.02em}
.stt b small{font:400 var(--fs-small)/1 var(--f-body);color:var(--brand-text)}
.stt li>span{display:block;margin-top:.5rem;font-size:var(--fs-small);color:var(--muted)}
@media (max-width:639.98px){.stt{grid-template-columns:repeat(2,minmax(0,1fr));row-gap:1.5rem}.stt li:nth-child(odd){border:0;padding-inline-start:0}}
/* Container-driven: a stat band in a narrow column (a hero side, a 1/3 column) steps 4 → 2 → 1 by its own width, and
   the numbers scale with it, so «12,000» never runs into its neighbour. */
.w-stats{container-type:inline-size}
@container (max-width:36rem){.stt{grid-template-columns:repeat(2,minmax(0,1fr));row-gap:1.5rem}.stt li{border:0;padding-inline-start:0}.stt li:nth-child(even){border-inline-start:1px solid var(--line);padding-inline-start:1.25rem}.stt b{flex-wrap:wrap;font-size:min(var(--fs-stat),14cqi)}.stt b .st{flex-basis:100%;font-size:.3em;line-height:1.6}}
@container (max-width:15rem){.stt{grid-template-columns:minmax(0,1fr)}.stt li:nth-child(even){border:0;padding-inline-start:0}.stt b{font-size:min(var(--fs-stat),24cqi)}}
/* Fix round 4 (CRITIQUE4 P1-13): three numbers stay one row (smaller) instead of two and an orphan. */
@container (min-width:15.01rem){.stt.stn-3{grid-template-columns:repeat(3,minmax(0,1fr))}.stt.stn-3 li{border:0;padding-inline-start:0}.stt.stn-3 li+li{border-inline-start:1px solid var(--line);padding-inline-start:1rem}.stt.stn-3 b{font-size:min(var(--fs-stat),7.5cqi)}}
.st-logo{display:block;width:72px;height:72px;margin-bottom:1rem;object-fit:contain}

/* ---------------------------------------------------------------- FAQ, insurance, branches, contact, CTA bands */
.fq{display:grid;grid-template-columns:minmax(0,.8fr) minmax(0,1.2fr);gap:clamp(2rem,6vw,5rem);align-items:start}
.fq .aside{display:grid;gap:1rem;position:sticky;top:7rem}
.fq .aside p{color:var(--ink-2)}
.fq.solo{grid-template-columns:minmax(0,1fr)}
@media (max-width:820px){.fq{grid-template-columns:minmax(0,1fr)}.fq .aside{position:static}}
.ins{display:grid;grid-template-columns:repeat(auto-fill,minmax(10rem,1fr));margin:0;padding:0;list-style:none;border-top:1px solid var(--line);border-inline-start:1px solid var(--line)}
.ins li{display:flex;align-items:center;justify-content:center;gap:.5rem;min-height:6rem;padding:1rem;border-bottom:1px solid var(--line);border-inline-end:1px solid var(--line);font:500 var(--fs-small)/1.3 var(--f-head);color:var(--muted);text-align:center}
.ins img{max-height:2.4rem;width:auto;object-fit:contain;filter:grayscale(1);opacity:.65;transition:filter var(--dur),opacity var(--dur)}
.ins li:hover img{filter:none;opacity:1}
.ins.ins-c1{grid-template-columns:minmax(0,1fr)}.ins.ins-c2{grid-template-columns:repeat(2,minmax(0,1fr))}
@media (min-width:640px){.ins.ins-c3{grid-template-columns:repeat(3,minmax(0,1fr))}.ins.ins-c4{grid-template-columns:repeat(4,minmax(0,1fr))}.ins.ins-c5{grid-template-columns:repeat(5,minmax(0,1fr))}}
@media (max-width:639.98px){.ins.ins-c3,.ins.ins-c4,.ins.ins-c5{grid-template-columns:repeat(2,minmax(0,1fr))}}
.mq{overflow:hidden;-webkit-mask-image:linear-gradient(90deg,transparent,#000 10%,#000 90%,transparent);mask-image:linear-gradient(90deg,transparent,#000 10%,#000 90%,transparent)}
.mq ul{display:flex;gap:3rem;width:max-content;margin:0;padding:0;list-style:none;animation:mq 40s linear infinite}
.mq:hover ul,.mq:focus-within ul{animation-play-state:paused}
.mq li{display:flex;align-items:center;gap:.5rem;color:var(--muted);font:500 var(--fs-small)/1 var(--f-head);white-space:nowrap}
.mq img{height:2rem;width:auto;filter:grayscale(1);opacity:.65}
@keyframes mq{to{transform:translateX(-50%)}}
[dir=rtl] .mq ul{animation-name:mq-r}@keyframes mq-r{to{transform:translateX(50%)}}
.br{display:grid;grid-template-columns:repeat(var(--brn,2),minmax(0,1fr));gap:1.25rem;margin:0;padding:0;list-style:none}
.br.n1{grid-template-columns:minmax(0,1fr)}
.br-card{display:flex;flex-direction:column;gap:.9rem;height:100%;padding:1.5rem;background:var(--surface);border:1px solid var(--line);border-radius:var(--r-md)}
.br-card h3{font-size:var(--fs-h3)}
.br-card .line{display:flex;align-items:flex-start;gap:.6rem;margin:0;color:var(--ink-2);font-size:var(--fs-small)}
.br-card .line .ic{color:var(--muted);margin-top:.15em;width:1.05rem;height:1.05rem}
.br-card .line a{color:var(--ink);text-decoration:none}
.br-card .acts{display:flex;flex-wrap:wrap;gap:.5rem;margin-top:auto;padding-top:.5rem}
.br-card details{border-top:1px solid var(--line);padding-top:.75rem}
.br-card summary{cursor:pointer;font-size:var(--fs-small);color:var(--ink-2)}
.br-map{margin-top:1.25rem}
.br-all{container-type:inline-size}
/* One full branch in a wide column: its card reads in two halves (name, address, phone | hours, actions). */
@container (min-width:44rem){.br-one .br-card{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr);grid-auto-flow:dense;column-gap:2.5rem;align-content:start}.br-one .br-card>*{grid-column:1}.br-one .br-card>details,.br-one .br-card>.acts{grid-column:2}.br-one .br-card>details{grid-row:1/span 2;border-top:0;padding-top:0}.br-one .br-card>.acts{grid-row:3;margin-top:0;align-self:end}}
.br-rows{display:grid;gap:.75rem;margin:1.25rem 0 0;padding:0;list-style:none}
.br-row{display:flex;flex-wrap:wrap;align-items:center;gap:.25rem 1.5rem;padding:.6rem 1.25rem;background:var(--surface);border:1px solid var(--line);border-radius:var(--r-md)}
.br-row h3{margin:0;font-size:var(--fs-body);font-weight:700}
.br-row details{flex:1 1 18rem;border:0;padding:0}.br-row summary{min-height:44px}
.br-row .acts{display:flex;flex-wrap:wrap;gap:.5rem;margin-inline-start:auto}
.br-map-row .emb.map{min-height:0}
.br-map-row .emb.map .emb-f{flex-direction:row;justify-content:flex-start;text-align:start;padding:.75rem 1.25rem;gap:1rem}
.br-map-row .emb-play{width:2.75rem;height:2.75rem;flex:none}
.br-map-row .emb-a{max-width:none}
.br-map-row .emb-t{margin-inline-start:auto;white-space:nowrap}
.hours{display:grid;margin:.6rem 0 0}
.hours>div{display:flex;flex-wrap:wrap;justify-content:space-between;gap:.25rem 1rem;padding:.45rem 0;border-bottom:1px solid var(--line);font-size:var(--fs-small)}
.hours>div:last-child{border-bottom:0}
.hours dt{color:var(--ink-2)}.hours dd{margin:0;color:var(--muted);font-variant-numeric:tabular-nums}
.hours .off dd{color:var(--price-old)}
@media (max-width:820px){.br{grid-template-columns:minmax(0,1fr)}}
.band{display:flex;flex-wrap:wrap;align-items:center;justify-content:space-between;gap:1rem 2rem;padding-block:1.75rem;border-block:1px solid var(--line)}
.band h2{margin:0;font-size:var(--fs-h3)}
.band p{margin:.25rem 0 0;color:var(--muted)}
.more{display:inline-flex;align-items:center;gap:.4rem;font-weight:500;text-decoration:none;color:var(--ink)}

/* ---------------------------------------------------------------- footer, credit, phone action bar, WhatsApp button */
.ft{padding-block:clamp(3rem,7vw,5rem) 2rem;background:var(--ft-bg);color:var(--ft-ink-2);--ink:var(--ft-ink);--ink-2:var(--ft-ink-2);--muted:var(--ft-muted);--line:var(--ft-line);--hc:var(--ft-ink)}
.ft a{color:var(--ft-ink-2);text-decoration:none}.ft a:hover{color:var(--ft-ink)}
.ft-top{display:grid;grid-template-columns:minmax(0,1.4fr) repeat(3,minmax(0,1fr));gap:2.5rem}
.ft .wm{font:var(--fw-brand) calc(var(--fs-brand) * 1.25)/1.1 var(--f-head);color:var(--ft-ink)}
.ft .pos{margin-top:.75rem;max-width:26em;font-size:var(--fs-small)}
.ft .hot{display:inline-flex;margin-top:1.25rem;font:var(--fw-num) calc(var(--fs-h3) * 1.2)/1 var(--f-num);color:var(--ft-ink);direction:ltr}
.ft h4{margin-bottom:.9rem;font:500 var(--fs-small)/1.4 var(--f-body);color:var(--ft-muted)}
.ft ul{display:grid;gap:.5rem;margin:0;padding:0;list-style:none;font-size:var(--fs-small)}
.ft-hrs{display:grid;gap:.6rem;margin:0;padding:0;list-style:none}.ft-h{display:grid;gap:.1rem}.ft-h b{font-weight:600;color:var(--ft-ink)}.ft-h span{font-size:var(--fs-small)}.ft .hours{margin:0}.ft .hours>div{border-color:var(--ft-line)}
.ft-bot{display:flex;flex-wrap:wrap;justify-content:space-between;gap:1rem;margin-top:3rem;padding-top:1.5rem;border-top:1px solid var(--ft-line);font-size:.82rem;color:var(--ft-muted)}
.ft-bot nav{display:flex;flex-wrap:wrap;gap:.5rem 1.25rem}
.ft .soc{display:flex;gap:.5rem;margin-top:1.25rem}
.ft .soc a{display:grid;place-items:center;width:2.4rem;height:2.4rem;border-radius:50%;border:1px solid var(--ft-line)}
@media (max-width:820px){.ft-top{grid-template-columns:minmax(0,1fr);gap:0}.ft-top>div:first-child{margin-bottom:1.5rem}.ft-col{border-top:1px solid var(--ft-line)}.ft-col summary{display:flex;justify-content:space-between;padding:1rem 0;cursor:pointer;list-style:none;color:var(--ft-ink)}.ft-col summary::-webkit-details-marker{display:none}.ft-col ul{padding-bottom:1rem}}
@media (min-width:821px){.ft-col summary{pointer-events:none;list-style:none;margin-bottom:.9rem;font-size:var(--fs-small);color:var(--ft-muted)}.ft-col summary::-webkit-details-marker{display:none}}
.credit{padding:.9rem 1rem;text-align:center;background:var(--ft-bg);border-top:1px solid var(--ft-line)}
.credit a{color:var(--ft-muted);font-size:.8rem;text-decoration:none}
.credit a:hover{color:var(--ft-ink);text-decoration:underline}
.credit.light{background:transparent;border-top:1px solid var(--line)}.credit.light a{color:var(--muted)}
/* Touch screens (phones and tablets): every link and toggle outside running text is at least 44 px tall. */
/* Tap targets of 44 px at every width (owner rule: phone, tablet and desktop alike). */
.ft ul{gap:0}.ft ul a,.ft-bot a,.credit a,.ft a[href^="tel:"],.br-card a[href^="tel:"]{display:inline-flex;align-items:center;min-height:44px}.br-card summary,.hours summary{display:flex;align-items:center;min-height:44px}.btn-l{min-height:44px;display:inline-flex;align-items:center}.ft .soc a{width:2.75rem;height:2.75rem}.btn-sm{min-height:44px}.sv-tabs button,.sv-tabs [role=tab]{min-height:44px}.br-card a,.br-card summary{min-height:44px;display:inline-flex;align-items:center}.top-tel,.langs a{min-height:44px;align-items:center}
/* Noir sets stats in a wide light numeral: on a phone three of them must still fit one row without touching. */
@media (max-width:639.98px){.th-noir .pf b{font-size:min(calc(var(--fs-pf) * .8),8.2vw)}.th-noir .pf li{padding-inline-end:.6rem;margin-inline-end:.6rem}}
/* Bold display type is 88 px on desktop: on a tablet a 7/12 column would set the H1 one word per line. */
@media (min-width:640px) and (max-width:1023.98px){.th-bold h1,.th-bold .e-heading.lv-h1{font-size:min(var(--fs-display),3.4rem);line-height:1.25}}
.nav a{display:inline-flex;align-items:center;justify-content:center;min-height:44px;min-width:44px}.ft .hot{align-items:center;min-height:44px}
.dock{position:fixed;inset-inline:0;bottom:0;z-index:40;display:grid;grid-template-columns:repeat(var(--dkn,3),minmax(0,1fr));gap:.5rem;padding:.6rem .75rem calc(.6rem + env(safe-area-inset-bottom));background:var(--bg);border-top:1px solid var(--line-2);box-shadow:0 -10px 24px -20px rgb(0 0 0/.35)}
.dock.n3{grid-template-columns:1fr 1fr 1.35fr}
.dock .btn{min-height:3rem;padding-inline:.5em;gap:.4em;font-size:.94rem;border-radius:var(--r-dock)}
.dock .btn-o,.dock .btn-wa{border-color:var(--line-2)}
body.has-dock{padding-bottom:calc(4.5rem + env(safe-area-inset-bottom))}html:has(body.has-dock){scroll-padding-bottom:5rem}
body.has-dock:has(.rq input:focus) .dock{display:none}
/* The action bar is for phones: from 640 the header carries book and WhatsApp. */
@media (min-width:640px){.dock{display:none}body.has-dock{padding-bottom:0}}
.wa-fab{position:fixed;z-index:40;inset-inline-end:1.5rem;bottom:1.5rem;display:none;align-items:center;gap:.6rem;height:3.5rem;padding:0 1.1rem 0 1rem;border-radius:999px;background:var(--wa);color:#fff;text-decoration:none;box-shadow:0 18px 36px -18px rgb(0 0 0/.45);font-weight:500}
.wa-fab .ic{width:1.6rem;height:1.6rem}
.wa-fab span{max-width:0;overflow:hidden;white-space:nowrap;transition:max-width var(--dur) var(--ease)}
.wa-fab:hover span,.wa-fab:focus-visible span{max-width:10rem}
@media (min-width:821px){.wa-fab{display:inline-flex}}
/* Spec 026 gaps: on desktop the header already carries WhatsApp, so the button waits in the page's side gutter (never
   over the hero picture) and comes in once the first screen has scrolled away, where scroll timelines exist. */
@media (min-width:821px){.wa-fab{inset-inline-end:max(1.5rem,calc((100vw - var(--maxw)) / 2 - 4.75rem));padding:0 1rem}}
@supports (animation-timeline:scroll()){@media (min-width:821px){.wa-fab{animation:fab-in linear both;animation-timeline:scroll(root);animation-range:70vh 95vh}}}
@keyframes fab-in{from{opacity:0;visibility:hidden;transform:translateY(1rem)}to{opacity:1;visibility:visible;transform:none}}
/* Spec 026 gaps: focal points of owner photos (doctor portraits, branch photos), steps of 10 %. */
img[class*="fx-"]{object-position:var(--fx,50%) var(--fy,50%)}
${Array.from({ length: 11 }, (_, i) => `.fx-${i}{--fx:${i * 10}%}.fy-${i}{--fy:${i * 10}%}`).join("")}
/* The next free slot from the booking API (ui.js); hidden until known. */
.nx{display:inline-flex;flex-direction:column;gap:.1rem;line-height:1.3}
.nx[hidden]{display:none}
.nx small{color:var(--muted);font-size:.78rem}
.nx b{color:var(--ok);font-weight:600;font-size:var(--fs-small)}
.nx-line{flex-direction:row;align-items:center;gap:.45rem;margin-top:.6rem;font-size:var(--fs-small)}
.nx-line::before{content:"";flex:none;width:.45rem;height:.45rem;border-radius:50%;background:var(--ok);box-shadow:0 0 0 3px var(--ok-soft)}
.nx-line small{font-size:inherit}
.dr-spot .bio{margin-top:1.25rem;max-width:36rem;color:var(--ink-2)}
.dr-spot .facts{display:flex;flex-wrap:wrap;gap:.35rem 1.5rem;margin-top:1rem;font-size:var(--fs-small);color:var(--muted)}
.dr-spot .actions{align-items:center;gap:1.25rem}
.br-card.has-ph{padding-top:0;overflow:hidden}
.br-card .br-ph{margin:0 -1.5rem .35rem;aspect-ratio:16/9;overflow:hidden;background:var(--sunken)}
.br-card .br-ph img{display:block;width:100%;height:100%;object-fit:cover}
.ts-g.only{grid-template-columns:minmax(0,22rem)}
.stt b .st{font-size:.36em;letter-spacing:2px;color:var(--star)}
.nf{min-height:50vh;display:grid;place-items:center;text-align:center}

/* ---------------------------------------------------------------- utility classes (STYLE cls) */
.balance{text-wrap:balance}.pretty{text-wrap:pretty}
.nowrap{white-space:nowrap}
.muted-links a{color:var(--muted)}.underline-links a{text-decoration:underline}
.uppercase{text-transform:uppercase;letter-spacing:.08em}
html:lang(ar) .uppercase{letter-spacing:0}
html:not([lang=ar]) [lang=ar]{font-family:var(--f-body);font-style:normal;letter-spacing:0;text-transform:none}html:not([lang=ar]) :is(h1,h2,h3,h4,.wm,.brand) [lang=ar]{font-family:var(--f-head)}
.lift{transition:transform var(--dur) var(--ease),border-color var(--dur)}.lift:hover{transform:translateY(-2px)}
.pill{border-radius:999px}
.raised{box-shadow:var(--el-card)}
.chip-cls{display:inline-flex}
.split-head{display:grid;grid-template-columns:minmax(0,1.1fr) minmax(0,.9fr);gap:2rem 4rem;align-items:end}
@media (max-width:820px){.split-head{grid-template-columns:minmax(0,1fr)}}
.sticky-intro{position:sticky;top:7rem;align-self:start}
.cl>.backdrop{position:absolute!important;inset:0;z-index:0;margin:0;border-radius:var(--r-lg)}
.cl:has(>.backdrop)>*:not(.backdrop){position:relative;z-index:1}
.cl:has(>.backdrop){padding:clamp(1.25rem,3vw,2.25rem);padding-inline-start:clamp(1.25rem,6vw,6rem)}
@media (max-width:820px){.cl:has(>.backdrop){padding:1rem}}
@media (max-width:820px){.sticky-intro{position:static}}
.bleed-start{margin-inline-start:calc((min(100vw,var(--maxw) + 2 * var(--gut)) - min(100vw - 2 * var(--gut),var(--maxw))) / -2)}
.bleed-end{margin-inline-end:calc((min(100vw,var(--maxw) + 2 * var(--gut)) - min(100vw - 2 * var(--gut),var(--maxw))) / -2)}
.dark{background:var(--band);color:var(--band-ink)}
.price-cls,.tabular{font-family:var(--f-num);font-variant-numeric:tabular-nums lining-nums}
.numbered{counter-reset:nb}.numbered>*{counter-increment:nb}
.snap-row{display:flex;overflow-x:auto;scroll-snap-type:x mandatory;gap:1rem;scrollbar-width:none}.snap-row>*{flex:0 0 auto;scroll-snap-align:start}
/* deprecated decorative classes (spec 025): kept so old pages render, drawn as quiet as possible, refused for new work */
.glass{background:var(--surface);border:1px solid var(--line)}
.dots,.grid,.glow,.split{position:relative}
.flat{box-shadow:none}

/* ---------------------------------------------------------------- motion (quiet; nothing hides content without JS) */
@media (prefers-reduced-motion:no-preference){
.js .an:not(.in){opacity:0}
.js .an.in{animation:an-rise var(--dur-in) var(--ease) both}
.js .an-fade.in{animation-name:an-fade}
.js .an-zoom.in{animation-name:an-zoom}
@keyframes an-fade{from{opacity:0}to{opacity:1}}
@keyframes an-rise{from{opacity:0;transform:translateY(var(--rise))}to{opacity:1;transform:none}}
@keyframes an-zoom{from{opacity:0;transform:scale(1.04)}to{opacity:1;transform:none}}
.hero-scale .e-image img{animation:an-zoom-img 1.2s var(--ease) both}
@keyframes an-zoom-img{from{transform:scale(1.04)}to{transform:none}}
}
@media (prefers-reduced-motion:reduce){html{scroll-behavior:auto}*,*::before,*::after{animation:none!important;transition:none!important}.mq ul{animation:none;flex-wrap:wrap;width:auto}}

/* ================================================================ fix round (2026-12-03, design-director critique) */
/* Honesty layer: what the published page will not show is badged in the editor and its preview. */
.is-ex,.is-req,[data-ex],[data-req]{position:relative;outline:1.5px dashed color-mix(in srgb,var(--accent,#b26b00) 70%,transparent);outline-offset:3px}
.is-ex::after,[data-ex]::after,.is-req::after,[data-req]::after{content:attr(data-ex);position:absolute;z-index:5;top:-.7rem;inset-inline-end:.4rem;padding:.1rem .5rem;border-radius:999px;background:#8a5a00;color:#fff;font:600 .68rem/1.5 var(--f-body);letter-spacing:0;text-transform:none;white-space:nowrap;pointer-events:none}
.is-req::after,[data-req]::after{content:attr(data-req);background:#3d5a80}
.is-req,[data-req]{outline-color:color-mix(in srgb,#3d5a80 70%,transparent)}
section.is-ex::after,section.is-req::after,.sc.is-ex::after,.sc.is-req::after{top:.5rem;inset-inline-end:.75rem}
li[data-ex]::after,figure[data-ex]::after{top:-.55rem}
.is-hint{opacity:.85;outline:1.5px dashed var(--line-2);outline-offset:3px;font-style:italic}
.is-hint::before{content:attr(data-hint) " · ";font-style:normal;font-weight:600;color:var(--muted)}
.ed-note{margin-top:.5rem;padding:.5rem .75rem;border:1px dashed var(--line-2);border-radius:var(--r-sm);color:var(--muted);font-size:var(--fs-small);background:color-mix(in srgb,var(--surface) 70%,transparent)}
.ed-note::before{content:"✎ ";}

/* P0-1 header: the clinic name is never cut; under 640 the CTA is its icon and the monogram square makes room. */
.brand{flex:1 1 auto;max-width:100%}
.brand-name .bn-short{display:none}
.top-end{min-width:0}
@media (max-width:639.98px){
.brand-name{font-size:clamp(15px,4.2vw,18px);line-height:1.15;display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:2;overflow:hidden}
.brand-name.has-short .bn-full{display:none}.brand-name.has-short .bn-short{display:inline}
.brand:not(.has-logo) .mk{display:none}
.top .brand{min-height:44px;align-items:center}
.brand img{width:2rem;height:2rem}
.top .hd-cta:has(.ic){width:2.75rem;min-width:2.75rem;padding:0;justify-content:center}
.top .hd-cta:has(.ic) span{position:absolute;width:1px;height:1px;overflow:hidden;clip-path:inset(50%);white-space:nowrap}
.top-in{gap:.6rem}
}
/* Nav from 960 px; between 960 and 1140 the phone number becomes its icon so the links fit. */
@media (min-width:960px){.nav{display:flex;gap:1.25rem}.menu{display:none}}
@media (min-width:960px) and (max-width:1139.98px){.top-tel{min-width:44px;justify-content:center}.top-tel span{position:absolute;width:1px;height:1px;overflow:hidden;clip-path:inset(50%)}.top-in{gap:1.25rem}}
@media (min-width:1140px){.nav{gap:1.85rem}}
/* Fix round 6 (CRITIQUE6 P2): links that do not fit beside the clinic name fold into the ☰ sheet (menu.ts sets
   .nav-fold); between 640 and 767 the WhatsApp button lives in the sheet too, so the name keeps its room. */
.top.nav-fold .nav{display:none}.top.nav-fold .menu{display:block}
@media (min-width:640px) and (max-width:767.98px){.top:not(.no-menu) .btn-wa{display:none}}

/* Phone action bar: opaque, full width, never floating; Noir keeps its rounder buttons. */
.dock.soft .btn{border-radius:999px}

/* P0-6 empty states: the text doctor card (no portraits), the spotlight without a photo, the rating line. */
.dr-text{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,15.5rem),1fr));gap:1rem;margin:0;padding:0;list-style:none}
.dr-text.dn-1{grid-template-columns:minmax(0,1fr);max-width:40rem}
.dr-text>li{display:flex}
/* Fix round 6 (CRITIQUE6 P1-3): cards in a row are one height (a card without credentials no longer makes the row
   ragged; its booking line sits at the foot like the others). The doctors page's phone list is compact. */
@media (max-width:639.98px){.dr-text:not(.snap-m)>li:has(>.dr-tc.no-cred){align-self:start}}
@media (max-width:639.98px){.dr-text:not(.snap-m){gap:.75rem}.dr-text:not(.snap-m) .dr-tc{padding:1rem 1.1rem}.dr-text:not(.snap-m) .dr-tc .tc-top{padding-bottom:.75rem}.dr-text:not(.snap-m) .dr-tc .creds,.dr-text:not(.snap-m) .dr-tc .tc-note{padding:.75rem 0}.dr-text:not(.snap-m) .dr-tc .bk{padding-top:.75rem}}
.dr-tc{display:flex;flex-direction:column;width:100%;padding:1.35rem;background:var(--surface);border:1px solid var(--line);border-radius:var(--r-md)}
.dr-tc .tc-top{display:flex;gap:.9rem;align-items:flex-start;padding-bottom:1rem;border-bottom:1px solid var(--line)}
.dr-tc h3{font-size:calc(var(--fs-h3) * .95);line-height:1.3}
.dr-tc .role{margin-top:.2rem;font-size:var(--fs-small);color:var(--muted);line-height:1.5}
.dr-tc .creds{display:grid;gap:.45rem;margin:0;padding:1rem 0;list-style:none;font-size:var(--fs-small);color:var(--ink-2)}
.dr-tc .creds li{display:flex;gap:.5rem;align-items:flex-start}.dr-tc .creds .ic{flex:none;margin-top:.2em;width:1rem;height:1rem;color:var(--muted)}
.dr-tc .bk{display:flex;flex-wrap:wrap;align-items:center;justify-content:space-between;gap:.75rem;margin-top:auto;padding-top:1rem;border-top:1px solid var(--line)}
.dr-tc .bk:not(:has(.nx)){justify-content:flex-end}
/* Fix round 4 (CRITIQUE4 P1-9): the monogram plate at a text card's head (flat: no highlight), the quiet no-credentials
   card, and the spotlight's monogram beside the name. */
.dr-tc .av,.who-m .av{flex:none;display:block;width:3.25rem;height:3.25rem;border-radius:var(--r-sm);overflow:hidden;border:1px solid var(--line)}
.dr-tc .av .pl-mono,.who-m .av .pl-mono{background:var(--plate-bg)}
.dr-tc .av .ltr-big{font-size:1.45rem}
.who-m{display:flex;align-items:center;gap:1rem}.who-m .av-l{width:4.5rem;height:4.5rem}.who-m .av-l .ltr-big{font-size:2rem}.who-m .who{margin:0}
.dr-tc .tc-note{margin:0;padding:1rem 0;font-size:var(--fs-small);color:var(--ink-2);line-height:1.6}

.dr-spot.no-ph{display:block;max-width:72rem;container-type:inline-size}
.dr-spot.no-ph .who{display:grid;gap:.25rem;margin-top:1.5rem}.dr-spot.no-ph .who h3{font:600 var(--fs-h3)/1.3 var(--f-head)}.dr-spot.no-ph .who span{color:var(--muted)}
.dr-spot.no-ph>div>:first-child{margin-top:0}
.dr-spot .sp-mono{display:none}
@media (min-width:1024px){.dr-spot.no-ph:has(>.sp-mono){display:grid;grid-template-columns:11rem minmax(0,1fr);column-gap:clamp(2rem,4vw,3.5rem);align-items:start;max-width:76rem}
.dr-spot .sp-mono{display:grid;place-items:center;width:11rem;aspect-ratio:1;border-radius:var(--r-lg);background:var(--plate-bg);border:1px solid var(--line)}
.dr-spot .sp-mono .ltr-big{font:var(--fw-display) 5.5rem/1 var(--f-head);color:var(--plate-letter)}
.dr-spot.no-ph:has(>.sp-mono) .who-m .av{display:none}}
/* One doctor, no portrait, in a wide column (library N3): who / bio / book on one side, the credentials on the other. */
@container (min-width:44rem){.dr-spot.no-ph>div{display:grid;grid-template-columns:minmax(0,1.15fr) minmax(0,1fr);column-gap:clamp(2rem,5cqi,4rem);align-items:start}
.dr-spot.no-ph>div>*{grid-column:1}.dr-spot.no-ph>div>.creds{grid-column:2;grid-row:1/span 6;grid-template-columns:minmax(0,1fr);margin:0;padding-inline-start:clamp(1.5rem,4cqi,3rem);border-inline-start:1px solid var(--line)}}
/* A doctor without a portrait among doctors with one (library C2): the card without the picture, never a letter plate. */
.dr-card.no-ph{padding-top:1.25rem;border-top:2px solid var(--line-2)}
.dr-spot.no-ph .bio{margin-top:1.25rem;color:var(--ink-2);max-width:38em}
.dr-spot.no-ph .facts{display:flex;flex-wrap:wrap;gap:.4rem 1.25rem;margin-top:1rem;color:var(--muted);font-size:var(--fs-small)}
.dr-spot.no-ph .actions{display:flex;flex-wrap:wrap;align-items:center;gap:1rem;margin-top:1.75rem}

/* P1-11: every doctor card keeps its actions on one baseline. */
.dr-grid>li{display:flex}.dr-grid>li>.dr-card{flex:1}.dr-card .act{margin-top:auto;padding-top:.85rem}
.ts-line{display:flex;flex-wrap:wrap;align-items:center;gap:.4rem .6rem;font-size:var(--fs-lead);color:var(--ink-2)}
.ts-line .stars{color:var(--star,#e0a100)}.ts-line b{font:var(--fw-num) 1.4em/1 var(--f-num);color:var(--ink)}
.ts-line .ts-go{display:inline-flex;align-items:center;gap:.35rem;min-height:44px;margin-inline-start:.4rem;color:var(--ink);font-size:var(--fs-small)}
.sv-bento.no-ic .ti{display:none}

/* Footer: two columns from 640 px (tablet), the accordion only on phones. */
@media (min-width:640px) and (max-width:820px){.ft-top{grid-template-columns:repeat(2,minmax(0,1fr));gap:2rem}.ft-top>div:first-child{grid-column:1/-1;margin-bottom:0}.ft-col{border-top:0}.ft-col summary{pointer-events:none;padding:0;margin-bottom:.9rem;color:var(--ft-muted);font-size:var(--fs-small)}}
/* P1-30 / P2-1: no light stripe between the footer and the platform bar; photo credits on one quiet line. */
.photo-credits{margin:0;padding:.75rem var(--gut);background:var(--ft-bg);color:var(--ft-muted);font-size:.75rem;text-align:center;white-space:nowrap;overflow-x:auto;scrollbar-width:none}
.photo-credits a{color:inherit}
/* P1-28: a closed day is quiet, never alarm-red. */
.hours .off dd,.hours .off dt{color:var(--muted)}

/* P0-7 the booking card (Clinical hero, reusable): title + price, stacked selects, five day chips with a pager, a time
   grid, one full-width confirm, the request form as a quiet link. */
.bk-compact{width:min(420px,100%);margin-inline:auto;overflow:visible}
.bk-compact .bk-hd{margin-bottom:1.1rem}.bk-compact .bk-hd h2{font-size:calc(var(--fs-h3) * 1.05)}.bk-compact .bk-hd .intro{margin-top:.25rem}
.bk-compact .bk-steps{grid-template-columns:minmax(0,1fr);gap:.8rem}
.bk-compact .bk-sel select{min-height:2.9rem}
.bk-compact .bk-sel{grid-column:1/-1}
.bk-step[data-step=day]{position:relative}
.bk-gap{margin:.45rem 0 0;font-size:var(--fs-small);color:var(--muted)}
.bk-dh{position:absolute;top:-1.95rem;inset-inline-end:0;z-index:1;display:flex;align-items:center;gap:.5rem;font-size:var(--fs-small);color:var(--muted)}
.bk-pgs{display:flex;gap:.25rem}
.bk-pg{display:grid;place-items:center;width:2.75rem;height:2.75rem;margin-block:-.7rem;border:0;border-radius:50%;background:none;color:var(--ink);font:500 1.35rem/1 var(--f-body);cursor:pointer}
.bk-pg:disabled{color:var(--line-2);cursor:default}
.bk-app .chip[hidden]{display:none!important}
.chips.days{display:grid;grid-template-columns:repeat(5,minmax(0,1fr));gap:.45rem;overflow:visible;flex-wrap:wrap}
.bk-app .chips.days .chip{min-width:0;padding:.5rem .2rem;flex-direction:column-reverse}
.bk-app .chips.days .chip small{font-size:.7rem;overflow:hidden;text-overflow:ellipsis;max-width:100%}
.chips.times{display:grid;grid-auto-flow:row;grid-template-rows:none;grid-template-columns:repeat(auto-fill,minmax(4.1rem,1fr));grid-auto-columns:auto;gap:.45rem;overflow:visible}
.bk-app .chips.times .chip{justify-content:center;border-radius:999px;padding-inline:.3rem;font-size:.86rem;white-space:nowrap}
.bk-more{margin-top:.5rem;min-height:44px;padding:0;border:0;background:none;color:var(--brand-text);font:inherit;font-size:var(--fs-small);cursor:pointer}
.bk-go{margin-top:1.1rem}
.bk-go:disabled{opacity:.45;cursor:not-allowed}
.bk-compact .bk-link{display:block;margin:.75rem auto 0;min-height:44px;color:var(--muted);font-size:var(--fs-small)}
.bk-compact .f-msg:empty{display:none}
.bk-compact:has(.bk-done) .bk-hd{display:none}

/* Phone first screen (fix round): the hero's proof row becomes ONE chip above the CTAs (the first proof: the rating,
   else the years, else the cases — the stats widget orders them so). */
@media (max-width:639.98px){
main>.sc:first-child .cl:has(>.lv-h1):has(>.e-buttons)>.w-stats{order:1}
main>.sc:first-child .cl:has(>.lv-h1):has(>.e-buttons)>.e-buttons{order:2}
main>.sc:first-child .cl:has(>.lv-h1):has(>.e-buttons)>.e-buttons~:not(.w-stats){order:3}
main>.sc:first-child .cl:has(>.lv-h1)>.w-stats .pf{display:flex;border:0;padding:0;margin:0}
main>.sc:first-child .cl:has(>.lv-h1)>.w-stats .pf li:not(:first-child){display:none}
main>.sc:first-child .cl:has(>.lv-h1)>.w-stats .pf li{display:inline-flex;align-items:center;gap:.45rem;margin:0;padding:.4rem .85rem;border:1px solid var(--line-2);border-radius:999px;background:var(--surface)}
main>.sc:first-child .cl:has(>.lv-h1)>.w-stats .pf b{font-size:1.05rem;line-height:1}
main>.sc:first-child .cl:has(>.lv-h1)>.w-stats .pf b .st{font-size:.7em}
main>.sc:first-child .cl:has(>.lv-h1)>.w-stats .pf li>span{margin:0;font-size:.8rem;white-space:nowrap}
/* A cover hero (Noir) keeps its proof in its own row under the CTAs: on a phone it is the same single chip. */
main>.sc:first-child .rw:not(:has(.lv-h1)) .w-stats .stt{display:flex;gap:0;border:0;padding:0}
main>.sc:first-child .rw:not(:has(.lv-h1)) .w-stats .stt li:not(:first-child){display:none}
main>.sc:first-child .rw:not(:has(.lv-h1)) .w-stats .stt li{display:inline-flex;align-items:center;gap:.45rem;margin:0;padding:.4rem .85rem;border:1px solid var(--line-2);border-radius:999px}
main>.sc:first-child .rw:not(:has(.lv-h1)) .w-stats .stt b{display:inline-flex;align-items:center;gap:.35rem;font-size:1.05rem;line-height:1;white-space:nowrap}main>.sc:first-child .rw:not(:has(.lv-h1)) .w-stats .stt b .st{display:inline;font-size:.7em;margin:0}
main>.sc:first-child .rw:not(:has(.lv-h1)) .w-stats .stt li>span{margin:0;font-size:.8rem;white-space:nowrap}
}
.ins-cap{margin:0 0 .75rem;font-size:var(--fs-small);color:var(--muted);letter-spacing:.01em}
/* Library B3: the bento's two half tiles wrap long names to four lines on a phone; one column under 480 px. */
@media (max-width:479.98px){.sv-bento,.sv-bento.n2{grid-template-columns:minmax(0,1fr)}}
/* Library A1: on a phone the callout sits under the photo, never over its lower third. */
@media (max-width:639.98px){.overlap-corner,.overlap-end{margin:.75rem 0 0}}
/* P1-21: a branch's hours say their main line before they are opened, with a chevron. */
.br-hrs summary{display:flex;align-items:center;gap:.5rem;width:100%;cursor:pointer;list-style:none;color:var(--ink-2);font-size:var(--fs-small)}
.br-hrs summary::-webkit-details-marker{display:none}
.br-hrs summary>.ic:first-child{flex:none;width:1rem;height:1rem;color:var(--muted)}
.br-hrs summary b{font-weight:600;color:var(--ink)}.br-hrs summary .hs{color:var(--muted)}
.br-hrs summary .chev{flex:none;margin-inline-start:auto;width:1rem;height:1rem;color:var(--muted);transition:transform var(--dur) var(--ease)}
.br-hrs[open] summary .chev{transform:rotate(180deg)}
.br-hrs .hours{margin-top:.25rem}
.br-card .line:has(>a){align-items:center}.br-card .line:has(>a) .ic{margin-top:0}
/* ---------------------------------------------------------------- fix round 2 (CRITIQUE2 §4) */
/* P1-8 Clinical booking hero: a 460 px card, the ring plate clipped by its panel, the copy centred on the card from
   1240; below 1240 the copy then the card (at most 560 px) — beside it at 1024 the day labels were cut. */
.bk-compact{width:min(460px,100%)}
.cl:has(>.backdrop){overflow:hidden;padding-inline-start:clamp(1rem,3vw,2.25rem)}
.cl:has(>.backdrop)>*:not(.backdrop){width:100%}
@media (min-width:1240px){.rw:has(>.cl>.backdrop)>.cl:not(:has(>.backdrop)){align-self:center;padding-top:0}}
@media (max-width:1023.98px){.rw:has(>.cl>.backdrop){grid-template-columns:minmax(0,1fr)}.rw>.cl:has(>.backdrop){width:min(560px,100%);margin-inline:auto}}
/* Fix round 6 (CRITIQUE6 P1-4): at 1024–1239 the booking card stands beside the headline (the first screen carries the
   product): the card keeps its 460 px (day labels whole), the copy takes the rest with a three-line H1. */
@media (min-width:1024px) and (max-width:1239.98px){.rw:has(>.cl>.backdrop){grid-template-columns:minmax(0,1fr) calc(460px + 2rem);column-gap:2rem}
.rw>.cl:has(>.backdrop){padding:1rem;width:auto}
.rw:has(>.cl>.backdrop) .e.e-heading.lv-h1{font-size:min(var(--fs-display),2.75rem)}}
.bk-app .chips.days .chip small{font-size:max(.78rem,12.5px);white-space:nowrap;text-overflow:clip}
/* P1-12 Bold header at 1024: the phone link goes before it can overprint the nav. */
@media (max-width:1179.98px){.th-bold .top-tel{display:none!important}}
/* P1-21 stars: the star colour darkened towards the ink so it holds 3:1 on light surfaces. */
.sf-dark .stars,.sf-ink .stars{color:#f2c14e}
/* Fix round 3: the decorative ring plate behind the booking card keeps its lines, not its filled dots. */
.backdrop .plate .f1,.backdrop .plate .f2{display:none}
.e-callout.nx-strip{display:none}
@media (min-width:821px) and (max-width:1023.98px){.e-callout.nx-strip{display:inline-flex;align-self:flex-start}}
/* P2-22 small text: «يبدأ من», day labels, review counts at least 12.5 px. */
.price small,.of-big small,.of-money small,.sv-row .price small,.score small,.bk-rate span{font-size:max(.8rem,12.5px)}
/* P2-23 inline links in the booking card / form at least 44 px tall. */
.bk-link,.f-alt a,.bk-compact .f-alt a{display:inline-flex;align-items:center;min-height:44px}
/* P2-24 the credits row wraps instead of running off a phone. */
.credit{display:flex;flex-wrap:wrap;justify-content:center;align-items:center;column-gap:.6rem;row-gap:0}
/* P0-1 a landing hero's treatment photo: at most 220 px tall on a phone. */
@media (max-width:639.98px){.sell-photo img,.sell-photo .pic{max-height:220px;object-fit:cover}}
/* Bold home poster on phones (theme rules stay unscoped by media). */
@media (max-width:639.98px){.th-bold .poster .e-image{box-shadow:-8px 8px 0 var(--accent);margin-inline-start:8px}}
@media (max-width:639.98px){.th-bold .poster .sv-row{grid-template-columns:2rem minmax(0,1fr) 2.4rem}.th-bold .poster .sv-row .go-c{width:2.4rem;height:2.4rem}}
/* Scroll fixes (S1–S4). The open phone menu lifts its whole header section above every later section, the dock and
   the WhatsApp button (a section's .in is a stacking context: z-index 1), and the page does not scroll behind it. */
.sc:has(details.menu[open]){z-index:80}
@media (max-width:959.98px){html:has(details.menu[open]){overflow:hidden}html:has(details.menu[open]) body{overflow:hidden}}
.menu .sheet .close{cursor:pointer}
/* Horizontal strips with a mouse: a thin scrollbar under every snap row, and photo credits wrap instead of scrolling. */
@media (hover:hover) and (pointer:fine){
.snap,.snap-row,.e-slides .ss,.dr-text.snap-m,.dr-grid.snap-m,.dr-rows.snap-m,.sv-cards.snap-m,.chips.days,.chips.times{scrollbar-width:thin;scrollbar-color:var(--line-2) transparent}
.snap::-webkit-scrollbar,.snap-row::-webkit-scrollbar,.e-slides .ss::-webkit-scrollbar,.snap-m::-webkit-scrollbar,.chips.days::-webkit-scrollbar,.chips.times::-webkit-scrollbar{display:block;height:6px}
.snap,.snap-row,.dr-text.snap-m,.dr-grid.snap-m,.dr-rows.snap-m,.sv-cards.snap-m{padding-bottom:.6rem}
}
.snap:focus-visible,.snap-row:focus-visible,.snap-m:focus-visible,.e-slides .ss:focus-visible{outline:2px solid var(--ink);outline-offset:4px}
.photo-credits{white-space:normal;overflow:visible;overflow-wrap:anywhere}
/* S5: nothing runs past the page edge (the body clips it). Proof strip: the stars wrap under the number and the
   number shrinks with its column; overlapping callouts stay inside the page gutter. */
.pf li,.pf b{min-width:0}
.pf b{flex-wrap:wrap}
.pf b .st{white-space:nowrap}
.w-stats .pf b{font-size:min(var(--fs-pf),9cqi)}
@media (max-width:639.98px){.w-stats .pf b{font-size:min(calc(var(--fs-pf) * .8),9cqi)}}
@media (min-width:821px){.overlap-corner{inset-inline-start:max(-2.75rem,calc(.5rem - var(--gut)))}.overlap-end{inset-inline-end:max(-1.25rem,calc(.5rem - var(--gut)))}}
`;
