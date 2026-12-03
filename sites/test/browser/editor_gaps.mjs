// Spec 026 gaps in a real browser: the theme picker applies a theme and «تراجع» undoes it; the photo search (stubbed
// Worker answer from the fixture server) puts a credited starter photo on a doctor's profile, and the doctors widget on
// the canvas shows it; the trust data saves (with the ways to pay and instalments); the composition swatches show for a selected node. Screenshots (Arabic,
// 1440×900) of each panel go to the output folder.
// Run: npm run build && (node editor/dev.ts &) && PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/editor_gaps.mjs [outdir]
import assert from "node:assert/strict";
import { mkdirSync } from "node:fs";
import { chromium } from "/opt/node-tools/node_modules/playwright/index.mjs";

const BASE = process.env.EDITOR_URL ?? "http://localhost:8787";
const OUT = process.argv[2] ?? "/tmp/editor-gaps";
mkdirSync(OUT, { recursive: true });

const browser = await chromium.launch();
const ctx = await browser.newContext({ viewport: { width: 1440, height: 900 }, locale: "ar-EG" });
const page = await ctx.newPage();
const errors = [];
page.on("pageerror", (e) => errors.push(e.message));
page.on("console", (m) => m.type() === "error" && !/favicon|images\.unsplash\.com|ERR_|net::/.test(m.text()) && errors.push(m.text()));
const snap = async (name) => {
  const f = `${OUT}/${name}.png`;
  await page.screenshot({ path: f });
  console.log("screenshot", f);
};
const api = (path) => page.evaluate(async (p) => (await (await fetch(p, { headers: { "x-csrf": "dev" } })).json()), path);
const frame = () => page.frameLocator("iframe.ed-frame");

await page.goto(`${BASE}/_editor/`);
await page.waitForSelector(".ed-tile");
await page.waitForTimeout(600);
const startPack = (await api("/_admin/pages")).site.theme.pack ?? null;

// 1. Theme picker: five live previews of the home page; apply another theme, then undo from the toast.
await page.click('.ed-tabbar button[role="tab"]:has-text("الشكل")');
await page.click(".ed-tp-open");
await page.waitForSelector(".ed-tp-item iframe");
await page.waitForTimeout(1500);
await snap("01-theme-picker");
const cur = await page.getAttribute(".ed-tp-item.on", "data-theme");
const other = cur === "atelier" ? "noir" : "atelier";
await page.click(`.ed-tp-item[data-theme="${other}"] .ed-tp-meta button`);
await page.waitForTimeout(1200);
assert.equal((await api("/_admin/pages")).site.theme.pack, other, "the theme is applied and saved");
await snap("02-theme-applied-undo-toast");
await page.click(".ed-toast-act");
await page.waitForTimeout(1200);
assert.equal((await api("/_admin/pages")).site.theme.pack ?? null, startPack, "«تراجع» restores the previous theme");
await page.keyboard.press("Escape");
await page.waitForTimeout(300);
await page.evaluate(() => document.querySelector(".ed-left")?.scrollTo(0, 0));
await snap("03-theme-panel-brand-colour");

// 2. Doctors on the site: a starter photo from «صور جاهزة» (stubbed search) on the first doctor, saved, on the canvas.
await page.click('.ed-tabbar button[role="tab"]:has-text("العيادة")');
await page.waitForSelector(".ed-docs li");
await page.click(".ed-docs li:first-child .ed-doc-main");
await page.click('.ed-doc-form .ed-photo-slot button:has-text("اختار صورة")');
await page.click('.ed-media-src button:has-text("صور جاهزة")');
await page.fill(".ed-stock-bar input[type=search]", "دكتور");
await page.click('.ed-stock-bar button[type="submit"]');
await page.waitForSelector(".ed-stock-item");
await page.waitForTimeout(1500);
await snap("04-photo-search");
const firstAuthor = (await page.locator(".ed-stock-item figcaption a").first().textContent()).trim();
await page.click(".ed-stock-item:first-child button");
await page.waitForSelector(".ed-doc-form .ed-credit");
assert.ok((await page.locator(".ed-doc-form .ed-credit").textContent()).includes(firstAuthor), "the photographer is credited");
assert.ok(await page.locator(".ed-doc-form .ed-note.warn").count(), "a model photo on a doctor is warned about");
await page.fill('.ed-doc-form input[placeholder="2008"]', "2006");
await page.click('.ed-doc-form button:has-text("احفظ الدكتور")');
await page.waitForTimeout(800);
const prof = (await api("/_admin/profiles")).doctors[0].profile;
assert.ok(prof?.stock?.provider === "unsplash" && prof.since === 2006, "the profile is saved");
const docImg = frame().locator('[class*="dr-"] img[src*="images.unsplash.com"]').first();
await docImg.waitFor({ timeout: 8000 });
await docImg.scrollIntoViewIfNeeded();
await page.waitForTimeout(1200);
await snap("05-doctors-panel-and-canvas");

// 3. Trust data: rating with source, founding year, cases; saved and shown back.
await page.click('.ed-clinic-tabs button:has-text("بيانات الثقة")');
await page.waitForSelector(".ed-trust");
await page.fill('.ed-trust input[placeholder="4.9"]', "4.9");
await page.fill('.ed-trust input[placeholder="312"]', "312");
await page.fill('.ed-trust input[placeholder="Google"]', "Google");
await page.fill('.ed-trust input[placeholder="2009"]', "2009");
await page.fill('.ed-trust input[placeholder="12000"]', "12000");
// Ways to pay and instalments (migration 20270504010000): two suggested chips and the instalments switch.
await page.click('.ed-trust .ed-btn.ghost:has-text("+ كاش")');
await page.click('.ed-trust .ed-btn.ghost:has-text("+ valU")');
await page.click('.ed-trust .ed-toggle:has-text("بتقسّط")');
await page.click('.ed-trust button:has-text("احفظ بيانات الثقة")');
await page.waitForTimeout(800);
const proof = (await api("/_admin/proof")).proof;
assert.deepEqual([proof.rating?.value, proof.rating?.count, proof.rating?.source, proof.founded, proof.cases?.value], [4.9, 312, "Google", 2009, 12000]);
assert.deepEqual([proof.payments, proof.instalments], [["كاش", "valU"], true], "ways to pay and instalments are saved");
await page.waitForSelector(".ed-trust-now");
await snap("06-trust-panel");
// Scroll the panel itself (not the page) to the ways to pay.
await page.evaluate(() => {
  const e = document.querySelector('.ed-trust [data-k="payments"]');
  let p = e.parentElement;
  while (p && p.scrollHeight <= p.clientHeight + 1) p = p.parentElement;
  if (p) p.scrollTop += e.getBoundingClientRect().top - p.getBoundingClientRect().top - 160;
});
await page.waitForTimeout(300);
await snap("06b-trust-payments");

// 4. Composition swatches in the style inspector for a heading on the canvas.
await page.click('.ed-tabbar button[role="tab"]:has-text("بناء"), .ed-tabbar button[role="tab"]:first-child');
await page.waitForTimeout(400);
const h = frame().locator("h1, h2").first();
await h.scrollIntoViewIfNeeded();
await h.click();
await page.waitForTimeout(300);
await page.click("#ed-tab-style");
await page.waitForSelector(".ed-compose .ed-sws");
await page.click('.ed-compose .ed-sws-type button:has-text("تحريري")');
await page.waitForTimeout(400);
await snap("07-style-inspector-composition");

assert.deepEqual(errors, [], "no script errors");
await browser.close();
console.log("editor gaps: ok");
