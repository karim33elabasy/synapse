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
await page.screenshot({ path: `${OUT}/template-pages-added.png` });
assert.deepEqual(errors, []);
console.log("template pages:", after.join(" "), "— ok");
await browser.close();
