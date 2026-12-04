// Responsive check (owner requirement: phone, tablet and desktop): every page of every whole-site template and every
// landing of the library (tools/render_all.ts) at 360, 390, 640, 768, 1024 and 1440 px, with online booking on (the stub of
// serve.mjs). Fails on: horizontal page overflow (names the widest offenders), a tap target under 44 px (links and
// buttons outside running text), not exactly one h1, an <img> without alt. Saves each site's first page at every
// width (first screen) and full page at 390 / 1440 in <dir>/shots, and the findings in <dir>/responsive.json.
//   deno run -A tools/render_all.ts <dir>/site && PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/responsive.mjs <dir> [keys]
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { join } from "node:path";
import { chromium } from "/opt/node-tools/node_modules/playwright/index.mjs";
import { flatUnsplash, serve } from "./serve.mjs";

const OUT = process.argv[2] ?? "/tmp/responsive";
const SITE = join(OUT, "site");
const INDEX = JSON.parse(readFileSync(join(SITE, "index.json"), "utf8"));
const ONLY = process.argv[3]?.split(",");
const WIDTHS = [360, 390, 640, 768, 1024, 1440];
const srv = serve(SITE);
const browser = await chromium.launch();
const report = {};
const fails = [];
mkdirSync(join(OUT, "shots"), { recursive: true });
for (const s of INDEX.filter((x) => !ONLY || ONLY.includes(x.key) || ONLY.includes(x.theme))) {
  srv.state.site = s.key;
  report[s.key] = {};
  for (const w of WIDTHS) {
    const phone = w < 640;
    const ctx = await browser.newContext({ viewport: { width: w, height: phone ? 844 : w < 1100 ? 1024 : 900 }, isMobile: phone, hasTouch: w < 1100, locale: "ar-EG" });
    const page = await ctx.newPage();
    await flatUnsplash(page);
    for (const [i, path] of s.pages.entries()) {
      await page.goto(`http://localhost:${srv.port()}${path}`, { waitUntil: "load" });
      await page.evaluate(() => document.fonts.ready);
      await page.waitForTimeout(250);
      const r = await page.evaluate(() => {
        const vw = document.documentElement.clientWidth;
        const over = document.documentElement.scrollWidth - vw;
        const wide = [];
        if (over > 0) {
          for (const el of document.querySelectorAll("body *")) {
            const b = el.getBoundingClientRect();
            if (b.width && (b.right > vw + 1 || b.left < -1)) {
              let p = el.parentElement, clipped = false;
              while (p && p !== document.body) { const o = getComputedStyle(p).overflowX; if (o === "auto" || o === "scroll" || o === "hidden" || o === "clip") { clipped = true; break; } p = p.parentElement; }
              if (!clipped) wide.push(`${el.tagName.toLowerCase()}.${String(el.className).split(" ").slice(0, 3).join(".")} [${Math.round(b.left)}..${Math.round(b.right)}]`);
            }
          }
        }
        const small = [];
        for (const el of document.querySelectorAll("a[href], button, summary, input, select")) {
          const b = el.getBoundingClientRect();
          const cs = getComputedStyle(el);
          if (!b.width || cs.visibility === "hidden" || cs.pointerEvents === "none" || el.closest("[hidden], .sheet, [aria-hidden=true]")) continue;
          if (el.type === "hidden" || el.closest(".hp, [tabindex='-1']")) continue;
          if (el.closest("p, li > span, .prose, .lede, figcaption, .credits, .photo-credits, .ft-legal, small")) continue; // links in running text
          if (el.type === "checkbox" || el.type === "radio") { const l = el.closest("label"); if (l && l.getBoundingClientRect().height >= 44) continue; }
          if (b.height < 44 && b.width < 44 || Math.min(b.height, b.width) < 24) small.push(`${el.tagName.toLowerCase()}.${String(el.className).split(" ")[0]} ${Math.round(b.width)}×${Math.round(b.height)} "${(el.textContent ?? el.value ?? "").trim().slice(0, 24)}"`);
        }
        // Fix round 4 (CRITIQUE4 P0-1): a wrapped Arabic display / section heading needs line-height ≥ 1.18 of its size,
        // or the hamza / dots of one line touch the line above (Alexandria 900 at 1.02 did).
        const tight = [];
        for (const hd of document.querySelectorAll("h1, h2")) {
          const cs = getComputedStyle(hd);
          const fs = parseFloat(cs.fontSize), lh = parseFloat(cs.lineHeight);
          if (!hd.getBoundingClientRect().height || !/[\u0600-\u06ff]/.test(hd.textContent ?? "")) continue;
          if (hd.getBoundingClientRect().height > lh * 1.5 && lh / fs < 1.18) tight.push(`${hd.tagName.toLowerCase()} ${(lh / fs).toFixed(2)} "${(hd.textContent ?? "").trim().slice(0, 24)}"`);
        }
        const h1 = document.querySelectorAll("h1").length;
        const noAlt = [...document.querySelectorAll("img")].filter((i) => !i.hasAttribute("alt")).map((i) => i.src.slice(-40));
        return { over, wide: wide.slice(0, 8), small: [...new Set(small)].slice(0, 12), h1, noAlt, tight };
      });
      report[s.key][`${path}@${w}`] = r;
      const at = `${s.key}${path} @${w}`;
      if (r.over > 0) fails.push(`${at}: page scrolls sideways by ${r.over}px — ${r.wide.join(", ")}`);
      if (r.small.length) fails.push(`${at}: tap targets under 44px — ${r.small.join("; ")}`);
      if (r.h1 !== 1) fails.push(`${at}: ${r.h1} h1`);
      if (r.tight.length) fails.push(`${at}: Arabic heading lines collide — ${r.tight.join("; ")}`);
      if (r.noAlt.length) fails.push(`${at}: img without alt — ${r.noAlt.join(", ")}`);
      // Fix round 2 (critique P0-1): a landing's first screen at 390×844 holds the H1, the treatment photo, the price
      // block (or the check-up line) when the clinic prices the service, and a WhatsApp / call / form action — all inside
      // the hero, above the fold (the sticky dock does not count).
      if (s.kind === "landing" && w === 390) {
        const f = await page.evaluate(() => {
          const hero = document.querySelector("main section");
          const top = (el) => (el ? el.getBoundingClientRect().top : Infinity);
          const vis = (sel) => [...(hero?.querySelectorAll(sel) ?? [])].filter((x) => x.getBoundingClientRect().height > 0);
          return {
            h1: top(hero?.querySelector("h1")),
            photo: Math.min(...vis("img").map(top)),
            act: Math.min(...vis('a[href*="wa.me"], a[href^="tel:"], form, button[type=submit], a[href^="#"]').map(top)),
            money: !!hero?.querySelector(".of-big, .of-ask"),
          };
        });
        if (!(f.h1 < 844)) fails.push(`${at}: fold — no h1 in the first screen`);
        if (!(f.photo < 844)) fails.push(`${at}: fold — the treatment photo is below the first screen (${Math.round(f.photo)})`);
        if (!(f.act < 844)) fails.push(`${at}: fold — no WhatsApp / call / form in the first screen (${Math.round(f.act)})`);
        if (!f.money) fails.push(`${at}: fold — the hero has no price block`);
      }
      // Fix round 5 (CRITIQUE5 P1-B/C): at 768 the first screen's H1 runs to at most three lines, and a form or booking
      // card in the hero is at least 320 px wide (it stacks under the copy below 1024, never a 200 px column).
      if (w === 768) {
        const t = await page.evaluate(() => {
          const hero = document.querySelector("main section");
          const h = hero?.querySelector("h1");
          const lines = h ? Math.round(h.getBoundingClientRect().height / (parseFloat(getComputedStyle(h).lineHeight) || 1)) : 0;
          const forms = [...(hero?.querySelectorAll(".w-form, .w-booking") ?? [])].map((x) => Math.round(x.getBoundingClientRect().width)).filter((x) => x > 0);
          return { lines, form: forms.length ? Math.min(...forms) : null };
        });
        if (t.lines > 3) fails.push(`${at}: the hero H1 runs to ${t.lines} lines (max 3)`);
        if (t.form !== null && t.form < 320) fails.push(`${at}: the hero form is ${t.form}px wide (min 320)`);
      }
      if (i === 0) {
        await page.screenshot({ path: join(OUT, "shots", `${s.key}-${w}.png`) });
        if (w === 390 || w === 1440) await page.screenshot({ path: join(OUT, "shots", `${s.key}-${w}-full.png`), fullPage: true });
      }
    }
    await ctx.close();
  }
  const n = fails.filter((f) => f.startsWith(s.key + "/")).length;
  console.log(s.key, n ? `${n} problems` : "ok");
}
writeFileSync(join(OUT, "responsive.json"), JSON.stringify(report, null, 2));
await browser.close();
srv.close();
if (fails.length) {
  console.error(fails.join("\n"));
  process.exit(1);
}
console.log("responsive: ok");
