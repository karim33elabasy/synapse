// The builder v2 editor in a real browser (spec 025 Phase B): drives the editor served by the local fixture server
// (`node editor/dev.ts`, fake clinic, no database) through the owner's main tasks and checks the saved drafts with the
// same validator as the Worker, then renders the page with the published renderer.
// Run: npm run build && (node editor/dev.ts &) && PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/editor_e2e.mjs [outdir]
import assert from "node:assert/strict";
import { mkdirSync, writeFileSync } from "node:fs";
import { deflateSync } from "node:zlib";
import { chromium } from "/opt/node-tools/node_modules/playwright/index.mjs";
import { render, validateSite } from "../../src/index.ts";

const BASE = process.env.EDITOR_URL ?? "http://localhost:8787";
const OUT = process.argv[2] ?? "/tmp/editor-e2e";
mkdirSync(OUT, { recursive: true });

/** A PNG of w×h in one colour with a darker band (a "photo" for the test). */
function png(w, h, [r, g, b]) {
  const crc = (buf) => {
    let c, k = -1;
    for (const x of buf) {
      c = (k ^ x) & 0xff;
      for (let i = 0; i < 8; i++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
      k = (k >>> 8) ^ c;
    }
    return (k ^ -1) >>> 0;
  };
  const chunk = (type, data) => {
    const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
    const td = Buffer.concat([Buffer.from(type), data]);
    const c = Buffer.alloc(4); c.writeUInt32BE(crc(td));
    return Buffer.concat([len, td, c]);
  };
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = 2;
  const raw = Buffer.alloc((w * 3 + 1) * h);
  for (let y = 0; y < h; y++) {
    raw[y * (w * 3 + 1)] = 0;
    for (let x = 0; x < w; x++) {
      const o = y * (w * 3 + 1) + 1 + x * 3;
      const band = y > h * 0.55 && y < h * 0.8 ? 0.55 : 1;
      const grad = 0.75 + 0.25 * (x / w);
      raw[o] = r * band * grad; raw[o + 1] = g * band * grad; raw[o + 2] = b * band * grad;
    }
  }
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk("IHDR", ihdr), chunk("IDAT", deflateSync(raw)), chunk("IEND", Buffer.alloc(0))]);
}

const browser = await chromium.launch();
const ctx = await browser.newContext({ viewport: { width: 1440, height: 900 }, locale: "ar-EG" });
const page = await ctx.newPage();
const errors = [];
page.on("pageerror", (e) => errors.push(e.message));
page.on("console", (m) => m.type() === "error" && !/favicon/.test(m.text()) && errors.push(m.text()));
let shot = 0;
const snap = async (name) => {
  const f = `${OUT}/${String(++shot).padStart(2, "0")}-${name}.png`;
  await page.screenshot({ path: f });
  console.log("screenshot", f);
};
const frame = () => page.frameLocator("iframe.ed-frame");
const frameBox = async () => page.locator("iframe.ed-frame").boundingBox();
const scale = async () => page.evaluate(() => {
  const f = document.querySelector("iframe.ed-frame");
  return f.getBoundingClientRect().width / f.offsetWidth;
});
/** Client coordinates of an element inside the canvas. */
async function inCanvas(selector, fx = 0.5, fy = 0.5, dy = 0) {
  const fb = await frameBox();
  const s = await scale();
  const r = await frame().locator(selector).first().evaluate((el, fy) => {
    // The point to reach sits in the middle of the frame (away from the edges where a drag scrolls).
    const b0 = el.getBoundingClientRect();
    el.ownerDocument.defaultView.scrollBy(0, b0.top + b0.height * fy - el.ownerDocument.defaultView.innerHeight / 2);
    const b = el.getBoundingClientRect();
    return { x: b.left, y: b.top, w: b.width, h: b.height };
  }, fy);
  return { x: fb.x + (r.x + r.w * fx) * s, y: fb.y + (r.y + r.h * fy + dy) * s };
}
async function drag(from, to, shotName) {
  await page.mouse.move(from.x, from.y);
  await page.mouse.down();
  for (let i = 1; i <= 12; i++) await page.mouse.move(from.x + (to.x - from.x) * i / 12, from.y + (to.y - from.y) * i / 12);
  await page.waitForTimeout(150);
  if (process.env.DEBUG) console.log("drag", JSON.stringify(from), JSON.stringify(to), await page.evaluate(async ([x, y]) => {
    const e = await window.__synapseEditor.engine();
    const f = e.frame.getBoundingClientRect();
    const el = e.doc.elementFromPoint((x - f.left) / e.scale, (y - f.top) / e.scale);
    const h = e.doc.querySelector("h2.e-heading")?.getBoundingClientRect();
    return JSON.stringify(e.targetAt((x - f.left) / e.scale, (y - f.top) / e.scale, "row")) + " scroll=" + e.win.scrollY + " el=" + el?.tagName + "." + el?.className + " fy=" + (y - f.top) / e.scale + " ftop=" + f.top + " h=" + JSON.stringify(h);
  }, [to.x, to.y]));
  if (shotName) await snap(shotName);
  await page.mouse.up();
  await page.waitForTimeout(250);
}
const tile = async (type) => {
  // The palette scrolls (more basic tiles since spec 026): bring the tile into view before measuring it.
  await page.locator(`.ed-tile[data-type="${type}"]`).scrollIntoViewIfNeeded();
  const b = await page.locator(`.ed-tile[data-type="${type}"]`).boundingBox();
  return { x: b.x + b.width / 2, y: b.y + b.height / 2 };
};
const pages = async () => page.evaluate(async () => (await (await fetch("/_admin/pages", { headers: { "x-csrf": "dev" } })).json()));
const waitSaved = async () => {
  await page.waitForFunction(() => /اتحفظ تلقائي/.test(document.querySelector(".ed-save")?.textContent ?? ""), null, { timeout: 15000 });
};
const sections = async () => frame().locator("main#main > section").count();

// 1. Open: the home page of the fixture clinic (a v1 template, opened as a v2 tree).
await page.goto(`${BASE}/_editor/`);
await page.waitForSelector(".ed-tile");
await page.waitForTimeout(800);
await snap("open-build-panel");
const startSections = await sections();
console.log("sections at start", startSections);

// 2. A heading dragged from the palette onto the canvas, between the first two sections.
const target = await inCanvas("main#main > section:nth-of-type(2)", 0.5, 0, 6);
await drag(await tile("heading"), target, "drag-heading-ghost");
assert.equal(await sections(), startSections + 1, "the heading got its own section");
// 3. Typed in place.
const newHeading = frame().locator(".e-heading.ed-ph, h2.e-heading").filter({ hasText: /عنوان جديد/ }).first();
await newHeading.dblclick();
await page.keyboard.press("Control+A");
await page.keyboard.type("ابتسامة صحية لكل العيلة");
await page.waitForTimeout(200);
await snap("inline-edit-heading");
await page.keyboard.press("Enter");
await page.waitForTimeout(300);
assert.ok(await frame().locator("h2.e-heading", { hasText: "ابتسامة صحية لكل العيلة" }).count() === 1, "inline text committed");

// 4. A two-column row: the row tile dropped into the new section, then the layout 1-1 from the toolbar.
const sec = frame().locator("main#main > section", { hasText: "ابتسامة صحية لكل العيلة" });
const secBox = await inCanvas("h2.e-heading:text('ابتسامة صحية لكل العيلة')", 0.5, 0.8);
await drag(await tile("row"), secBox);
await page.locator(".ed-toolbar .ed-tb-txt", { hasText: /توزيع الأعمدة/ }).click();
await page.locator(".ed-pop.layouts button[title='1-1']").click();
await page.waitForTimeout(300);
assert.equal(await sec.locator(".rw.l-1-1").count(), 1, "row with two columns");
await snap("row-two-columns");

// 5. An image into the first column; a picture uploaded through the library (resized, WebP), with its description.
const col = await inCanvas("main#main > section:has(h2:text('ابتسامة صحية لكل العيلة')) .rw.l-1-1 > .cl", 0.5, 0.5);
await drag(await tile("image"), col);
await page.locator(".ed-toolbar button[title='غيّر الصورة']").click();
await page.waitForSelector(".ed-dialog-card.media");
// The upload button opens the browser's chooser through pickFiles() (pick.ts); in the app it is the app's picker.
const [chooser] = await Promise.all([page.waitForEvent("filechooser"), page.locator(".ed-dialog-card.media .ed-upload").click()]);
await chooser.setFiles([
  { name: "smile.png", mimeType: "image/png", buffer: png(1600, 1000, [40, 140, 200]) },
  { name: "clinic.png", mimeType: "image/png", buffer: png(1200, 800, [230, 160, 90]) },
]);
await page.waitForSelector(".ed-media-item:nth-child(2)", { timeout: 20000 });
await snap("media-library-upload");
await page.locator(".ed-media-item").first().click();
await page.waitForTimeout(300);
// The inspector asks for the description (alt): required.
await page.locator(".ed-right .ed-tabs button", { hasText: "المحتوى" }).click();
const alt = page.locator(".ed-right .ed-f", { hasText: "وصف الصورة" }).locator("input").first();
await alt.fill("ابتسامة مريض بعد التبييض");
await page.waitForTimeout(300);
assert.equal(await sec.locator("figure.e-image img").count(), 1, "image on the canvas");
await snap("image-with-alt");

// 6. Section background picture with overlay: the visible "upload background" action of the section toolbar.
await sec.locator(".in").first().click({ position: { x: 6, y: 6 }, force: true }).catch(() => null);
await page.evaluate(() => null);
await page.locator(".ed-crumbs button").first().click();
await page.locator(".ed-toolbar .ed-tb-txt", { hasText: "ارفع خلفية" }).click();
await page.locator(".ed-media-item").nth(1).click();
await page.waitForTimeout(300);
await page.locator(".ed-right .ed-tabs button", { hasText: "الشكل" }).click();
await snap("section-background");

// 7. Palette: the Theme tab, a preset, a custom primary; the canvas restyles at once.
await page.locator(".ed-tabbar button", { hasText: "الشكل" }).click();
await page.locator(".ed-presets button").nth(4).click();
await page.waitForTimeout(500);
await snap("theme-palette");
// Spec 026: the theme tab lists the five design-language themes; picking one restyles the canvas.
assert.equal(await page.locator(".ed-themes button[data-theme]").count(), 5, "five themes listed");
for (const k of ["noir", "atelier"]) {
  await page.locator(`.ed-themes button[data-theme=${k}]`).click();
  await page.waitForFunction((th) => document.querySelector("iframe.ed-frame")?.contentDocument?.body?.className.includes("th-" + th), k, { timeout: 10000 });
  assert.equal(await page.locator(`.ed-themes button[data-theme=${k}]`).getAttribute("aria-checked"), "true");
  await snap(`theme-${k}`);
}
await page.locator(".ed-tabbar button", { hasText: "بناء" }).click();

// 8. Phone: hide the new heading there only.
await page.locator(".ed-top button[aria-label='موبايل']").click();
await page.waitForTimeout(400);
await frame().locator("h2.e-heading", { hasText: "ابتسامة صحية لكل العيلة" }).click();
await page.locator(".ed-toolbar button[aria-label='إخفاء على موبايل']").click();
await page.waitForTimeout(300);
assert.equal(await frame().locator("h2.e-heading[data-ed-hidden]").count(), 1, "hidden on phone (dimmed in the editor)");
await snap("phone-hidden-heading");
await page.locator(".ed-top button[aria-label='كمبيوتر']").click();

// 9. A clinic widget: doctors, from «ويدجتس العيادة».
await page.locator(".ed-seg2 button", { hasText: "ويدجتس العيادة" }).click();
const last = await inCanvas("main#main > section:last-of-type", 0.5, 0.95);
await drag(await tile("doctors"), last);
await page.waitForTimeout(300);
await snap("clinic-widget-doctors");

// 10. A ready section from the library.
await page.locator(".ed-quiet button", { hasText: "سكشنات جاهزة" }).click();
await page.waitForSelector(".ed-card");
const before = await sections();
await page.locator(".ed-card .ed-btn", { hasText: "أضف" }).first().click();
await page.waitForTimeout(500);
assert.equal(await sections(), before + 1, "library section inserted");
await snap("library-section");

// 11. Undo / redo.
await page.keyboard.press("Escape");
await page.locator(".ed-top button[aria-label='تراجع']").click();
await page.waitForTimeout(300);
assert.equal(await sections(), before, "undo removes the library section");
await page.locator(".ed-top button[aria-label='إعادة']").click();
await page.waitForTimeout(300);
assert.equal(await sections(), before + 1, "redo brings it back");

// 12. Saved, reloaded: the draft is the same and valid.
await waitSaved();
await snap("autosaved");
const saved = await pages();
await page.reload();
await page.waitForSelector(".ed-tile");
await page.waitForTimeout(800);
assert.equal(await sections(), before + 1, "after reload");
const home = saved.pages.find((p) => p.slug === "");
assert.equal(home.draft.schema, 2);
const v = validateSite(saved.site, saved.pages, saved.languages);
assert.deepEqual(v.errors, [], "validateSite passes");
// 13. The published renderer's output holds what was built.
const files = render(saved.site, saved.pages, saved.data, { languages: saved.languages, rootDomain: "bondxtech.com" });
const html = files.find((f) => f.path === "index.html").body;
const css = files.filter((f) => f.path.endsWith(".css")).map((f) => f.body).join("\n");
assert.ok(html.includes("ابتسامة صحية لكل العيلة"), "heading published");
assert.ok(/class="rw l-1-1/.test(html), "two-column row published");
assert.ok(/<img[^>]+alt="ابتسامة مريض بعد التبييض"/.test(html), "image with alt published");
assert.ok(/background-image:url\("\/media\/[0-9a-f]{32}\.webp"\)/.test(css), "section background picture in the page CSS");
assert.ok(/@media \(max-width:639\.98px\)\{[^}]*display:none!important/.test(css), "hidden on phone only");
assert.ok(html.includes("w-doctors"), "doctors widget published");
writeFileSync(`${OUT}/published-index.html`, html);

// 1280×800 view of the result, with the layers tree.
await page.setViewportSize({ width: 1280, height: 800 });
await page.locator(".ed-quiet button", { hasText: "الطبقات" }).click().catch(() => null);
await page.waitForTimeout(400);
await snap("1280x800-layers");
console.log("errors in the page:", errors.length ? errors : "none");
assert.deepEqual(errors, []);
await browser.close();
console.log("editor e2e: ok");
