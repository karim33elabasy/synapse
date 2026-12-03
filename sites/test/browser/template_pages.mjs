// «Use this template» on the home page brings the whole site: every page of the template that the site lacks (about,
// services, doctors, contact) is added, the home gets the template's sections and its menu header, and a toast says how
// many pages came. Fixture server: npm run build && (node editor/dev.ts &) && PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/template_pages.mjs [outdir]
import assert from "node:assert/strict";
import { mkdirSync } from "node:fs";
import { chromium } from "/opt/node-tools/node_modules/playwright/index.mjs";

const BASE = process.env.EDITOR_URL ?? "http://localhost:8787";
const OUT = process.argv[2] ?? "/tmp/template-pages";
mkdirSync(OUT, { recursive: true });
const browser = await chromium.launch();
const page = await (await browser.newContext({ viewport: { width: 1440, height: 900 }, locale: "ar-EG" })).newPage();
const errors = [];
page.on("pageerror", (e) => errors.push(e.message));
await page.goto(`${BASE}/_editor/`);
await page.waitForSelector(".ed-tile");
const slugs = () => page.evaluate(() => window.__synapseEditor.state().bundle.pages.map((p) => p.slug));
const before = await slugs();
await page.evaluate(() => window.__synapseEditor.setState({ dialog: "templates" }));
await page.locator(".ed-tpl", { hasText: "نوار — فخم" }).locator(".ed-btn").click();
// Fix round: the home has content, so the editor asks — «استبدل المحتوى الحالي» (default, undoable) or «أضف تحت».
await page.locator(".ed-tpl-ask").waitFor({ timeout: 5000 });
await page.screenshot({ path: `${OUT}/template-ask.png` });
await page.locator(".ed-tpl-ask .ed-btn.primary").click();
await page.waitForFunction((n) => window.__synapseEditor.state().bundle.pages.length > n, before.length, { timeout: 15000 });
await page.waitForTimeout(800);
const after = await slugs();
for (const s of ["about", "services", "doctors", "contact"]) assert.ok(after.includes(s), `page ${s} added (${after})`);
assert.equal(after.filter((s) => s === "privacy").length, 1, "no second privacy page");
const header = await page.evaluate(() => {
  const st = window.__synapseEditor.state();
  return JSON.stringify(st.bundle.pages.find((p) => p.slug === "").draft.header ?? null);
});
assert.ok(header.includes('"menu":"custom"'), "the template's menu header on the home page");
// Replaced, not stacked: the home has exactly one H1 (the template's).
const h1s = await page.evaluate(() => {
  const st = window.__synapseEditor.state();
  const home = st.bundle.pages.find((p) => p.slug === "");
  return (JSON.stringify(st.working[home.id].sections).match(/"level":"h1"/g) ?? []).length;
});
assert.equal(h1s, 1, "one H1 after «استبدل»");
await page.screenshot({ path: `${OUT}/template-pages-added.png` });
// Fix round: the canvas badges the template's examples «مثال»; the pre-publish panel lists what the live site leaves
// out, «ده بتاعي» confirms one row (it leaves the list), «ارجع» goes back without publishing.
const frame = page.frameLocator("iframe.ed-frame");
await frame.locator('[data-ex="مثال"]').first().waitFor({ timeout: 10000 });
await page.locator(".ed-btn.publish").click();
await page.locator(".ed-prepub").waitFor({ timeout: 5000 });
const rows = page.locator(".ed-prepub-list li");
const n0 = await page.evaluate(() => window.__synapseEditor.state().working && document.querySelectorAll(".ed-prepub-list li").length);
assert.ok(n0 > 0, "the panel lists rows");
await page.screenshot({ path: `${OUT}/prepublish-panel.png` });
const mine = page.locator(".ed-prepub-list li .ed-btn:not(.ghost)").first();
const label = await rows.filter({ has: page.locator(".ed-btn:not(.ghost)") }).first().locator("b").textContent();
await mine.click();
await page.waitForTimeout(300);
const left = await page.locator(".ed-prepub-list li b").allTextContents();
assert.ok(left.length < n0 || !left.includes(label), `«ده بتاعي» confirmed «${label}»`);
await page.locator(".ed-prepub .ed-row .ed-btn:not(.primary)").click();
assert.equal(await page.locator(".ed-prepub").count(), 0);
assert.deepEqual(errors, []);
console.log("template pages:", after.join(" "), "— ok");
await browser.close();
