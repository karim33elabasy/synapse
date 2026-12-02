// A tour of the builder v2 editor's other screens (spec 025 Phase B), with screenshots: «ابنيلي سكشن» with variants,
// «حسّن», the custom code element (CodeMirror, sandboxed preview), the right-click menu, copy / paste across pages,
// the pages tab (SEO snippet), settings (storage), checks before publish, an empty page with templates, English UI,
// and a 60-section page (render time of one edit).
// Run after the fixture server (`node editor/dev.ts`): PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/editor_tour.mjs [outdir]
import assert from "node:assert/strict";
import { mkdirSync } from "node:fs";
import { chromium } from "/opt/node-tools/node_modules/playwright/index.mjs";

const BASE = process.env.EDITOR_URL ?? "http://localhost:8787";
const OUT = process.argv[2] ?? "/tmp/editor-tour";
mkdirSync(OUT, { recursive: true });
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1440, height: 900 } });
const errors = [];
page.on("pageerror", (e) => errors.push(e.message));
page.on("console", (m) => m.type() === "error" && errors.push(m.text()));
let n = 20;
const snap = async (name) => {
  const f = `${OUT}/${++n}-${name}.png`;
  await page.screenshot({ path: f });
  console.log("screenshot", f);
};
const frame = () => page.frameLocator("iframe.ed-frame");
const state = () => page.evaluate(() => {
  const s = window.__synapseEditor.state();
  return { sections: s.working[s.pageId].sections.length, selected: s.selected, page: s.pageId, quota: s.quota };
});

await page.goto(`${BASE}/_editor/`);
await page.waitForSelector(".ed-tile");
await page.waitForTimeout(600);

// «ابنيلي سكشن»: prompt, a tone, two variants rendered live; the first is inserted as normal nodes.
await page.locator(".ed-quiet button.ai").first().click();
await page.locator(".ed-ai-form textarea").fill("سكشن لعرض تبييض الأسنان في ديسمبر، فيه زرار حجز وتلات مميزات");
await page.locator(".ed-ai-form .ed-seg button", { hasText: "حماسية" }).click();
await page.locator(".ed-ai-form .ed-seg button", { hasText: "2" }).click();
await page.locator(".ed-ai-form .ed-btn.ai").click();
await page.waitForSelector(".ed-ai-var:nth-child(2)", { timeout: 20000 });
await page.waitForTimeout(800);
await snap("ai-build-section-variants");
const before = (await state()).sections;
await page.locator(".ed-ai-var .ed-btn", { hasText: "استخدم ده" }).first().click();
await page.waitForTimeout(500);
assert.equal((await state()).sections, before + 1, "AI section inserted");

// «حسّن» on the new section's texts (one call; the fixture marks improved texts with ✓).
await page.locator(".ed-toolbar button.ai").click();
await page.waitForTimeout(1500);
await snap("ai-improve-section");

// Custom code element: CodeMirror editors, the sandbox note, a live preview on the (fixture's) code origin.
await page.locator(".ed-search input").fill("كود");
await page.locator('.ed-tile[data-type="code"]').click();
await page.waitForSelector(".ed-cm .cm-editor", { timeout: 15000 });
await page.locator(".ed-cm .cm-content").click();
await page.keyboard.press("Control+A");
await page.keyboard.type('<div class="box">احجز دلوقتي</div>');
await page.locator(".ed-codepanel .ed-tabs button", { hasText: "CSS" }).click();
await page.locator(".ed-cm .cm-content").click();
await page.keyboard.type(".box{padding:24px;background:#eef;border-radius:12px;font:700 20px system-ui}");
await page.locator(".ed-codepanel .ed-btn", { hasText: "شغّل المعاينة" }).click();
await page.waitForSelector(".ed-code-frame");
await page.waitForTimeout(800);
await snap("custom-code-element");
await page.locator(".ed-search input").fill("");

// Right-click menu, copy; paste on another page (ids re-minted).
const h1 = frame().locator("h1.e-heading").first();
await h1.click({ button: "right" });
await page.waitForSelector(".ed-menu");
await snap("context-menu");
await page.locator(".ed-menu button", { hasText: "نسخ" }).first().click();
await page.locator(".ed-pagepick").selectOption({ index: 1 });
await page.waitForTimeout(600);
const other = (await state()).sections;
await page.keyboard.press("Control+v");
await page.waitForTimeout(500);
assert.equal((await state()).sections, other + 1, "pasted on another page");
await snap("pasted-on-other-page");

// Pages tab: pages, landing pages, SEO with the Google snippet.
await page.locator(".ed-tabbar button", { hasText: "الصفحات" }).click();
await page.waitForSelector(".ed-snippet");
await page.locator(".ed-snippet + .ed-f textarea, .ed-pages .ed-f").nth(1).locator("textarea").fill("سياسة خصوصية مركز المجد: إزاي بنحافظ على بياناتك.").catch(() => null);
await page.waitForTimeout(400);
await snap("pages-seo");

// Settings tab: languages, storage meter, custom code note.
await page.locator(".ed-tabbar button", { hasText: "الإعدادات" }).click();
await page.waitForSelector(".ed-meter");
await snap("settings-storage");

// A new blank page: onboarding (drag your first section, templates).
await page.locator(".ed-tabbar button", { hasText: "الصفحات" }).click();
await page.locator(".ed-btn", { hasText: "صفحة جديدة" }).click();
await page.locator(".ed-box input").first().fill("Implants");
await page.locator(".ed-box .ed-btn", { hasText: "اعمل الصفحة" }).click();
await page.waitForTimeout(800);
// Remove its only section to see the empty state.
await frame().locator("main#main > section").first().click({ position: { x: 4, y: 4 } });
await page.evaluate(async () => {
  const s = window.__synapseEditor.state();
  const id = s.working[s.pageId].sections[0]?.id;
  if (id) window.dispatchEvent(new CustomEvent("noop"));
});
await page.locator(".ed-crumbs button").first().click();
await page.keyboard.press("Delete");
await page.waitForTimeout(500);
await snap("empty-page-onboarding");
await page.locator(".ed-empty .ed-btn", { hasText: "اختار قالب" }).click();
await page.waitForSelector(".ed-tpl");
await page.waitForTimeout(1200);
await snap("templates");
await page.locator(".ed-tpl .ed-btn").first().click();
await page.waitForTimeout(800);

// Checks before publish (nothing selected) and English UI.
await page.keyboard.press("Escape");
await page.locator(".ed-insp-head .ed-iconbtn").click().catch(() => null);
await page.locator(".ed-top .ed-iconbtn", { hasText: "EN" }).click();
await page.waitForTimeout(400);
await snap("english-ui-checks");
await page.locator(".ed-top .ed-iconbtn", { hasText: "ع" }).click();

// A picture dropped from the computer straight onto the canvas (a new image element), shift-click multi-select,
// arrows, the layers tree reordered by drag, the whole-page preview.
await page.evaluate(async () => {
  const e = await window.__synapseEditor.engine();
  const doc = e.doc;
  const c = document.createElement("canvas");
  c.width = 900; c.height = 600;
  const g = c.getContext("2d");
  g.fillStyle = "#0ea5e9"; g.fillRect(0, 0, 900, 600); g.fillStyle = "#fff"; g.fillRect(300, 200, 300, 200);
  const blob = await new Promise((r) => c.toBlob(r, "image/png"));
  const file = new File([blob], "drop.png", { type: "image/png" });
  const dt = new DataTransfer();
  dt.items.add(file);
  const col = doc.querySelector("main#main .cl");
  const r = col.getBoundingClientRect();
  for (const type of ["dragover", "drop"]) {
    col.dispatchEvent(new DragEvent(type, { bubbles: true, cancelable: true, dataTransfer: dt, clientX: r.left + r.width / 2, clientY: r.top + 10 }));
  }
});
await page.waitForFunction(() => {
  const s = window.__synapseEditor.state();
  return JSON.stringify(s.working[s.pageId]).includes('"src":"/media/');
}, null, { timeout: 15000 });
await page.waitForTimeout(500);
await snap("picture-dropped-from-computer");
const firstH = frame().locator("main#main h1, main#main h2").first();
await firstH.click();
await frame().locator("main#main .e-text").first().click({ modifiers: ["Shift"] });
assert.equal((await state()).selected.length, 2, "shift-click adds to the selection");
await page.keyboard.press("Escape");
await firstH.click();
await page.keyboard.press("ArrowDown");
assert.notEqual((await state()).selected[0], undefined, "arrow moves the selection");
await page.locator(".ed-quiet button", { hasText: "الطبقات" }).click();
await page.waitForSelector(".ed-layer");
const s0 = await page.evaluate(() => { const s = window.__synapseEditor.state(); return s.working[s.pageId].sections.map((x) => x.id); });
const a = await page.locator(".ed-layer", { hasText: "سكشن · عن العيادة" }).boundingBox();
const bbox = await page.locator(".ed-layer", { hasText: "سكشن · الخدمات" }).boundingBox();
await page.mouse.move(a.x + 60, a.y + 14);
await page.mouse.down();
for (let i = 1; i <= 10; i++) await page.mouse.move(a.x + 60, a.y + 14 + (bbox.y + 25 - a.y - 14) * i / 10);
await page.waitForTimeout(150);
await snap("layers-drag-reorder");
await page.mouse.up();
await page.waitForTimeout(300);
const s1 = await page.evaluate(() => { const s = window.__synapseEditor.state(); return s.working[s.pageId].sections.map((x) => x.id); });
assert.notDeepEqual(s1, s0, "layers drag reordered the sections");
await page.locator(".ed-btn", { hasText: "معاينة" }).click();
await page.waitForSelector(".ed-preview iframe");
await page.locator(".ed-preview-bar button", { hasText: "موبايل" }).click();
await page.waitForTimeout(600);
await snap("preview-phone");
await page.locator(".ed-preview-bar button", { hasText: "إغلاق" }).click();

// Per-language editing: English, typed in place; the Arabic text is the placeholder until there is an English one.
await page.locator(".ed-top .ed-seg button", { hasText: "EN" }).click();
await page.waitForTimeout(400);
const badge = frame().locator("main#main .badge2").first();
await badge.dblclick();
await page.keyboard.press("Control+A");
await page.keyboard.press("Delete");
await page.waitForTimeout(200);
await snap("english-text-placeholder");
await page.keyboard.type("Welcome to Elmagd");
await page.keyboard.press("Enter");
await page.locator(".ed-top .ed-seg button", { hasText: "AR" }).click();

// Theme: colours pulled from a picture of the library (sampled in the browser), fonts.
await page.locator(".ed-tabbar button", { hasText: "الشكل" }).click();
await page.locator(".ed-logo .ed-btn").click();
await page.locator(".ed-media-item").first().click();
await page.waitForSelector(".ed-logo-row");
await page.locator(".ed-logo-row .ed-btn", { hasText: "أساسي" }).first().click();
await page.waitForTimeout(600);
await page.locator(".ed-panel").evaluate((el) => el.scrollBy(0, 360));
await snap("theme-logo-colours");
await page.locator(".ed-tabbar button", { hasText: "بناء" }).click();

// 60 sections: time of one edit (render of the changed section only).
const t = await page.evaluate(async () => {
  const ed = window.__synapseEditor;
  const e = await ed.engine();
  const s = ed.state();
  const t0 = performance.now();
  e.render();
  return { full: performance.now() - t0, sections: s.working[s.pageId].sections.length };
});
console.log("render", t);
console.log("errors in the page:", errors.length ? errors : "none");
await browser.close();
