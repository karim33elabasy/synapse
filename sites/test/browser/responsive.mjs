// Responsive check (owner requirement: phone, tablet and desktop): each theme's home at 360, 390, 768, 1024 and 1440
// px. Fails on horizontal page overflow (names the widest offenders), and reports tap targets under 44 px (links and
// buttons outside running text). Saves a first-screen and a full-page screenshot per width.
//   deno run -A tools/render_themes.ts <dir>/site --gaps && PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/responsive.mjs <dir> [themes]
import { createServer } from "node:http";
import { readFileSync, existsSync, statSync, writeFileSync, mkdirSync } from "node:fs";
import { join, extname } from "node:path";
import { chromium } from "/opt/node-tools/node_modules/playwright/index.mjs";

const OUT = process.argv[2] ?? "/tmp/responsive";
const THEMES = process.argv[3]?.split(",") ?? ["clinical", "atelier", "warm", "bold", "noir"];
const WIDTHS = [360, 390, 768, 1024, 1440];
const SITE = join(OUT, "site");
const FONTS = new URL("../../fonts/v3/", import.meta.url).pathname;
const TYPES = { ".html": "text/html; charset=utf-8", ".css": "text/css", ".js": "text/javascript", ".woff2": "font/woff2", ".svg": "image/svg+xml" };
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
const report = {};
const fails = [];
mkdirSync(join(OUT, "shots"), { recursive: true });
for (const t of THEMES) {
  current = t;
  report[t] = {};
  for (const w of WIDTHS) {
    const phone = w < 640;
    const ctx = await browser.newContext({ viewport: { width: w, height: phone ? 844 : w < 1100 ? 1024 : 900 }, isMobile: phone, hasTouch: w < 1100, locale: "ar-EG" });
    const page = await ctx.newPage();
    // The starter photos are hotlinked from Unsplash; the check does not need them (layout reserves their box).
    await page.route(/images\.unsplash\.com/, (r) => r.fulfill({ status: 200, contentType: "image/svg+xml", body: '<svg xmlns="http://www.w3.org/2000/svg" width="8" height="10"><rect width="8" height="10" fill="#cfc8bd"/></svg>' }));
    await page.goto(`http://localhost:${port}/`, { waitUntil: "load" });
    await page.evaluate(() => document.fonts.ready);
    await page.waitForTimeout(300);
    const r = await page.evaluate(() => {
      const vw = document.documentElement.clientWidth;
      const over = document.documentElement.scrollWidth - vw;
      const wide = [];
      if (over > 0) {
        for (const el of document.querySelectorAll("body *")) {
          const b = el.getBoundingClientRect();
          if (b.width && (b.right > vw + 1 || b.left < -1)) {
            // Inside a horizontal scroller (snap rows) is fine.
            let p = el.parentElement, clipped = false;
            while (p && p !== document.body) { const o = getComputedStyle(p).overflowX; if (o === "auto" || o === "scroll" || o === "hidden" || o === "clip") { clipped = true; break; } p = p.parentElement; }
            if (!clipped) wide.push(`${el.tagName.toLowerCase()}.${String(el.className).split(" ").slice(0, 3).join(".")} [${Math.round(b.left)}..${Math.round(b.right)}]`);
          }
        }
      }
      const small = [];
      for (const el of document.querySelectorAll("a[href], button, summary, input, select")) {
        const b = el.getBoundingClientRect();
        if (!b.width || getComputedStyle(el).visibility === "hidden" || getComputedStyle(el).pointerEvents === "none") continue;
        if (el.closest("p, li > span, .prose, .lede, figcaption, .credits, .ft-legal, small")) continue; // links in running text
        if (b.height < 44 && b.width < 44 || Math.min(b.height, b.width) < 24) small.push(`${el.tagName.toLowerCase()}.${String(el.className).split(" ")[0]} ${Math.round(b.width)}×${Math.round(b.height)} "${(el.textContent ?? "").trim().slice(0, 24)}"`);
      }
      return { over, wide: wide.slice(0, 8), small: [...new Set(small)].slice(0, 12) };
    });
    report[t][w] = r;
    if (r.over > 0) fails.push(`${t} @${w}: page scrolls sideways by ${r.over}px — ${r.wide.join(", ")}`);
    await page.screenshot({ path: join(OUT, "shots", `${t}-${w}.png`) });
    await page.screenshot({ path: join(OUT, "shots", `${t}-${w}-full.png`), fullPage: true });
    console.log(t, w, r.over > 0 ? `OVERFLOW ${r.over}px` : "ok", r.small.length ? `small targets: ${r.small.length}` : "");
    await ctx.close();
  }
}
writeFileSync(join(OUT, "responsive.json"), JSON.stringify(report, null, 2));
await browser.close();
server.close();
if (fails.length) {
  console.error(fails.join("\n"));
  process.exit(1);
}
console.log("responsive: ok");
