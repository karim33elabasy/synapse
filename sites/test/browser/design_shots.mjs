// Screenshots of the design-language themes (spec 026): serves a rendered site folder (tools/render_themes.ts) with
// the fonts of sites/fonts/v3 at /_fonts/, and captures each theme's home at 1440 (desktop) and 390 (phone, 2x), full
// page and first screen, plus the page weight (HTML + CSS + JS, fonts) and a few accessibility facts.
//   deno run -A tools/render_themes.ts <dir>/site && PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/design_shots.mjs <dir>
import { createServer } from "node:http";
import { readFileSync, existsSync, statSync, writeFileSync, mkdirSync } from "node:fs";
import { join, extname } from "node:path";
import { chromium } from "/opt/node-tools/node_modules/playwright/index.mjs";

const OUT = process.argv[2];
const ONLY = process.argv[3]?.split(",");
const SITE = join(OUT, "site");
const FONTS = new URL("../../fonts/v3/", import.meta.url).pathname;
const TYPES = { ".html": "text/html; charset=utf-8", ".css": "text/css", ".js": "text/javascript", ".woff2": "font/woff2", ".svg": "image/svg+xml", ".xml": "text/xml" };
let current = "";
const server = createServer((req, res) => {
  const url = new URL(req.url, "http://x");
  let file = url.pathname.startsWith("/_fonts/") ? join(FONTS, url.pathname.slice(8)) : join(SITE, current, url.pathname);
  if (existsSync(file) && statSync(file).isDirectory()) file = join(file, "index.html");
  if (!existsSync(file)) { res.writeHead(404); return res.end(); }
  res.writeHead(200, { "content-type": TYPES[extname(file)] ?? "application/octet-stream" });
  res.end(readFileSync(file));
}).listen(0);
const port = server.address().port;
const browser = await chromium.launch();
const themes = ONLY ?? ["atelier", "clinical", "warm", "bold", "noir", "atelier-nophoto", "clinical-nophoto", "warm-nophoto", "bold-nophoto", "noir-nophoto", "legacy-clinical"];
const report = {};
mkdirSync(OUT, { recursive: true });
for (const t of themes) {
  current = t;
  for (const [dev, vp] of [["desktop", { width: 1440, height: 900, deviceScaleFactor: 1 }], ["phone", { width: 390, height: 844, deviceScaleFactor: 2, isMobile: true, hasTouch: true }]]) {
    const ctx = await browser.newContext({ viewport: { width: vp.width, height: vp.height }, deviceScaleFactor: vp.deviceScaleFactor, isMobile: vp.isMobile, hasTouch: vp.hasTouch, locale: "ar-EG" });
    const page = await ctx.newPage();
    const bytes = { doc: 0, font: 0, img: 0, other: 0 };
    page.on("response", async (r) => {
      try {
        const b = (await r.body()).length;
        const ty = r.request().resourceType();
        if (ty === "font") bytes.font += b; else if (ty === "image") bytes.img += b; else bytes.doc += b;
      } catch { /* aborted */ }
    });
    await page.goto(`http://localhost:${port}/`, { waitUntil: "networkidle" });
    await page.evaluate(async () => { await document.fonts.ready; for (let y = 0; y < document.body.scrollHeight; y += 600) { window.scrollTo(0, y); await new Promise((r) => setTimeout(r, 40)); } window.scrollTo(0, 0); });
    await page.waitForTimeout(500);
    await page.screenshot({ path: join(OUT, `${t}-${dev}-fold.png`) });
    await page.screenshot({ path: join(OUT, `${t}-${dev}.png`), fullPage: true });
    if (dev === "desktop") {
      report[t] = { bytes, facts: await page.evaluate(() => {
        const h1 = document.querySelector("h1");
        const cs = h1 ? getComputedStyle(h1) : null;
        const body = getComputedStyle(document.body);
        const heads = [...document.querySelectorAll("h1,h2,h3")].map((h) => h.tagName);
        const noAlt = [...document.querySelectorAll("img")].filter((i) => !i.hasAttribute("alt")).length;
        const fonts = [...document.fonts].filter((f) => f.status === "loaded").map((f) => `${f.family} ${f.weight}`);
        const hscroll = document.documentElement.scrollWidth > innerWidth;
        return { h1: h1?.textContent, h1Font: cs?.fontFamily, h1Size: cs?.fontSize, bodySize: body.fontSize, heads: heads.join(" "), noAlt, fonts, hscroll };
      }) };
    } else {
      report[t].phoneHscroll = await page.evaluate(() => document.documentElement.scrollWidth > innerWidth);
      report[t].phoneBytes = bytes;
    }
    await ctx.close();
  }
  console.log(t, JSON.stringify(report[t].bytes), report[t].facts.h1Size, report[t].facts.fonts.length, "fonts");
}
writeFileSync(join(OUT, "report.json"), JSON.stringify(report, null, 2));
await browser.close();
server.close();
