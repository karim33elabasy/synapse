// Proof shots of the design language (tools/render_all.ts output, booking stub ON): each theme's home at 390 / 768 /
// 1440 (first screen at deviceScaleFactor 2, full page at 1), one landing per theme at 390 (first screen + full), and
// the doctors section of each home at every width (letter plates: no portraits in the fixtures). Into <dir>/shots-final.
//   PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/final_shots.mjs <dir> [landing keys, comma-separated]
import { mkdirSync } from "node:fs";
import { join } from "node:path";
import { chromium } from "/opt/node-tools/node_modules/playwright/index.mjs";
import { serve } from "./serve.mjs";

const OUT = process.argv[2] ?? "/tmp/responsive";
const LANDINGS = (process.argv[3] ?? "p_atelier_whitening,p_clinical_dental_offer,p_warm_pediatrics_visit,p_bold_whitening,p_noir_hollywood,p_bold_laser").split(",");
const SHOTS = join(OUT, "shots-final");
mkdirSync(SHOTS, { recursive: true });
const srv = serve(join(OUT, "site"));
const browser = await chromium.launch();
const THEMES = ["atelier", "clinical", "warm", "bold", "noir"];
const W = { 390: 844, 768: 1024, 1440: 900 };

async function open(site, path, w, dsf, full = false) {
  srv.state.site = site;
  const phone = w < 640;
  const ctx = await browser.newContext({ viewport: { width: w, height: W[w] }, deviceScaleFactor: dsf, isMobile: phone, hasTouch: w < 1100, locale: "ar-EG" });
  const page = await ctx.newPage();
  await page.goto(`http://localhost:${srv.port()}${path}`, { waitUntil: "networkidle" });
  await page.evaluate(() => document.fonts.ready);
  // Lazy images: scroll through once so the full page has every photo.
  if (full) await page.evaluate(async () => { document.documentElement.style.scrollBehavior = "auto"; for (let y = 0; y < document.body.scrollHeight; y += 400) { scrollTo(0, y); await new Promise((r) => setTimeout(r, 140)); } scrollTo(0, 0); });
  await page.waitForTimeout(1200);
  return { ctx, page };
}

for (const t of THEMES) {
  for (const w of [390, 768, 1440]) {
    let { ctx, page } = await open(`${t}_home`, "/", w, 2);
    await page.screenshot({ path: join(SHOTS, `${t}-home-${w}-fold.png`) });
    await ctx.close();
    ({ ctx, page } = await open(`${t}_home`, "/", w, 1, true));
    await page.screenshot({ path: join(SHOTS, `${t}-home-${w}-full.png`), fullPage: true });
    const dr = page.locator(".w-doctors").first();
    if (await dr.count()) { await dr.scrollIntoViewIfNeeded(); await page.waitForTimeout(200); await dr.screenshot({ path: join(SHOTS, `${t}-doctors-${w}.png`) }); }
    await ctx.close();
  }
  console.log(t, "home");
}
for (const key of LANDINGS) {
  const site = (await import("node:fs")).readFileSync(join(OUT, "site", "index.json"), "utf8");
  const s = JSON.parse(site).find((x) => x.key === key);
  if (!s) { console.error("no landing", key); continue; }
  let { ctx, page } = await open(key, s.pages[0], 390, 2);
  await page.screenshot({ path: join(SHOTS, `${key}-390-fold.png`) });
  await ctx.close();
  ({ ctx, page } = await open(key, s.pages[0], 390, 1, true));
  await page.screenshot({ path: join(SHOTS, `${key}-390-full.png`), fullPage: true });
  await ctx.close();
  console.log(key);
}
await browser.close();
srv.close();
