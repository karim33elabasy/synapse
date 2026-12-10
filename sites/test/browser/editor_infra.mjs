// Infra round in a real browser: Settings › redirects (add, a reserved address refused, a valid one saved into the home
// page) and the domain panel (records shown, «اتأكد دلوقتي» → live, remove).
// Screenshots go to the output folder.
// Run: npm run build && (DOMAIN=on node editor/dev.ts &) && PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/editor_infra.mjs [outdir]
import assert from "node:assert/strict";
import { mkdirSync } from "node:fs";
import { chromium } from "/opt/node-tools/node_modules/playwright/index.mjs";

const BASE = process.env.EDITOR_URL ?? "http://localhost:8787";
const OUT = process.argv[2] ?? "/tmp/editor-infra";
mkdirSync(OUT, { recursive: true });

const browser = await chromium.launch();
const ctx = await browser.newContext({ viewport: { width: 1440, height: 900 }, locale: "ar-EG" });
const page = await ctx.newPage();
const errors = [];
page.on("pageerror", (e) => errors.push(e.message));
page.on("console", (m) => m.type() === "error" && !/favicon|images\.unsplash\.com|ERR_|net::|status of 4\d\d/.test(m.text()) && errors.push(m.text()));
const snap = async (name) => {
  await page.screenshot({ path: `${OUT}/${name}.png`, fullPage: false });
  console.log("screenshot", `${OUT}/${name}.png`);
};
const api = (path) => page.evaluate(async (p) => (await (await fetch(p, { headers: { "x-csrf": "dev" } })).json()), path);

await page.goto(`${BASE}/_editor/`);
await page.waitForSelector(".ed-tile");
await page.waitForTimeout(600);
await page.locator(".ed-tabbar button", { hasText: "الإعدادات" }).click();
const sec = page.locator('section[data-k="redirects"]');
await sec.scrollIntoViewIfNeeded();

// 1. Redirects: a reserved address is refused on the spot, a valid rule is kept.
await sec.locator("button", { hasText: "ضيف تحويل" }).click();
const from = sec.locator('input[aria-label="العنوان القديم"]').first();
const to = sec.locator('input[aria-label="العنوان الجديد"]').first();
await from.fill("/_api/booking");
await to.fill("/");
await page.waitForTimeout(300);
assert.match(await sec.innerText(), /عنوان خاص بالنظام/);
await from.fill("/old-offer");
await to.fill("https://example.com/new");
await page.waitForTimeout(300);
assert.doesNotMatch(await sec.innerText(), /عنوان خاص بالنظام/);
await snap("01-redirects");

// The rule is in the home page's draft (autosaved).
await page.waitForTimeout(2500);
const b = await api("/_admin/pages");
const home = b.pages.find((p) => p.slug === "");
assert.deepEqual(home.draft.page.redirects, [{ from: "/old-offer", to: "https://example.com/new", code: 301 }]);

// 2. Domain panel: connect, records, check now → live, toggle, remove.
const dom = page.locator('section[data-k="domain"]');
await dom.scrollIntoViewIfNeeded();
await dom.locator('input[aria-label="الدومين"]').fill("www.elmagd-clinic.com");
await dom.locator("button", { hasText: "وصّل الدومين" }).click();
await dom.locator("code", { hasText: "sites.bondxtech.com" }).waitFor();
const txt = await dom.innerText();
assert.match(txt, /CNAME/);
assert.match(txt, /_cf-custom-hostname\.www\.elmagd-clinic\.com/);
assert.match(txt, /مستني إعدادات الدومين/);
await snap("02-domain-records");
await dom.locator("button", { hasText: "اتأكد دلوقتي" }).click();
await dom.locator(".st.ok").waitFor();
assert.match(await dom.innerText(), /انشر الموقع تاني/);
await snap("03-domain-live");
page.once("dialog", (d) => d.accept());
await dom.locator("button", { hasText: "شيل الدومين" }).click();
await page.locator(".ed-dialog button", { hasText: /^(تمام|أيوه|احذف|شيل|موافق|نعم)/ }).first().click().catch(() => null);
await page.waitForTimeout(500);

assert.deepEqual(errors, []);
console.log("editor_infra: ok");
await browser.close();
