// Builder v2 Phases C–D in a real browser (Chromium, Arabic, 1440×900), against the fixture server
// (`node editor/dev.ts`). Covers: the picture library (upload → crop → use → delete refused while used → remove from
// the page → delete works and the storage drops; folders), three library sections found by search, a saved block
// reused on another page, version history (checkpoint, change, compare, restore), AI «ابنيلي صفحة كاملة» with the
// fixture's stubbed answer, and a contact sheet of every library thumbnail. "hostpick": the editor with a FAKE app
// bridge (caps.pick) — no <input type=file> is ever activated and the picture arrives through the bridge's pieces;
// "guard": the app's file guard script (lib/core/widgets/app_web_view_guard.dart) on a plain page with a file input.
// Run: PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/editor_phase_c.mjs <outdir>
import assert from "node:assert/strict";
import { mkdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { chromium } from "/opt/node-tools/node_modules/playwright/index.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const BASE = process.env.EDITOR_URL ?? "http://localhost:8787";
const OUT = process.argv[2] ?? "/tmp/editor-phase-c";
const ONLY = process.env.ONLY ? new Set(process.env.ONLY.split(",")) : null;
mkdirSync(OUT, { recursive: true });
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1440, height: 900 } });
const errors = [];
page.on("pageerror", (e) => errors.push(e.message));
page.on("console", (m) => m.type() === "error" && !/Failed to load resource/.test(m.text()) && errors.push(m.text()));
let n = 0;
const snap = async (name) => {
  const f = `${OUT}/c${String(++n).padStart(2, "0")}-${name}.png`;
  await page.screenshot({ path: f });
  console.log("screenshot", f);
};
const st = () => page.evaluate(() => {
  const s = window.__synapseEditor.state();
  return { sections: s.working[s.pageId].sections.length, selected: s.selected, page: s.pageId, storage: s.storage, media: s.bundle.media,
    save: s.save, draft: JSON.stringify(s.working[s.pageId]), pages: s.bundle.pages.map((p) => ({ id: p.id, slug: p.slug })) };
});
const saved = async () => {
  for (let i = 0; i < 40; i++) {
    if ((await st()).save === "saved") return;
    await page.waitForTimeout(250);
  }
};
const step = (k) => !ONLY || ONLY.has(k);

await page.goto(`${BASE}/_editor/`);
await page.waitForSelector(".ed-tile");
await page.waitForTimeout(600);

// ------------------------------------------------------------------------------------------------ media
if (step("media")) {
  // An image element, then «اختار صورة» → the library in pick mode → upload → crop → use the crop.
  await page.locator(".ed-search input").fill("صورة");
  await page.locator('.ed-tile[data-type="image"]').first().click();
  await page.locator(".ed-search input").fill("");
  await page.locator(".ed-imgpick .ed-btn.primary").first().click();
  await page.waitForSelector(".ed-dialog-card.media");
  // In a browser pickFiles() opens a transient file input (pick.ts); inside the app the app's picker (step "hostpick").
  const [chooser] = await Promise.all([page.waitForEvent("filechooser"), page.locator(".ed-dialog-card.media .ed-upload").click()]);
  await chooser.setFiles(join(here, "../fixtures/photo_wide.jpg"));
  await page.waitForSelector(".ed-media-det", { timeout: 20000 });
  await page.waitForFunction(() => window.__synapseEditor.state().bundle.media[0]?.variants?.length === 3, null, { timeout: 20000 });
  const up = (await st()).media[0];
  assert.deepEqual(up.variants.map((v) => v.w), [480, 960, 1600], "phone sizes made at upload");
  await snap("media-uploaded-with-sizes");
  await page.locator(".ed-media-det .ed-btn", { hasText: "قص ولف" }).click();
  await page.waitForSelector(".ed-crop-rect");
  await page.locator(".ed-seg button", { hasText: "1:1" }).click();
  await page.locator(".ed-iconbtn[aria-label='لف يمين']").click();
  await page.waitForTimeout(300);
  const h = await page.locator(".ed-crop-h.h-se").boundingBox();
  await page.mouse.move(h.x + 7, h.y + 7);
  await page.mouse.down();
  await page.mouse.move(h.x - 120, h.y - 120, { steps: 6 });
  await page.mouse.up();
  assert.notEqual(await page.locator(".ed-crop-rect").getAttribute("aria-valuetext"), "0,350 1300×1300", "the crop was resized");
  await snap("media-crop-rotate");
  await page.locator(".ed-btn.primary", { hasText: "احفظ نسخة جديدة" }).click();
  await page.waitForFunction((f) => window.__synapseEditor.state().bundle.media.length === 2 && window.__synapseEditor.state().bundle.media[0].file !== f, up.file, { timeout: 20000 });
  const crop = (await st()).media[0];
  assert.equal(crop.derived_from, up.file, "the crop remembers its original");
  assert.ok(crop.width < up.width, "the crop is smaller");
  await page.locator(".ed-media-det .ed-btn.primary", { hasText: "اختار" }).click();
  await page.waitForTimeout(400);
  await page.locator(".ed-f", { hasText: "وصف الصورة" }).locator("input, textarea").first().fill("واجهة العيادة");
  assert.ok((await st()).draft.includes(crop.url), "the page uses the crop");
  await saved();
  const before = (await page.evaluate(() => fetch("/_admin/storage", { headers: { "x-csrf": "dev" } }).then((r) => r.json()))).total;

  // A folder, the two pictures moved into it.
  await page.locator(".ed-tabbar button", { hasText: "الإعدادات" }).click();
  await page.locator(".ed-btn", { hasText: "مكتبة الصور" }).click();
  await page.waitForSelector(".ed-folders");
  await page.locator(".ed-folders .ed-btn", { hasText: "فولدر جديد" }).click();
  await page.locator(".ed-folder-new input").fill("عيادة");
  await page.keyboard.press("Enter");
  await page.waitForTimeout(300);
  await page.locator(".ed-folder", { hasText: "كل الصور" }).click();
  for (const c of await page.locator(".ed-media-check input").all()) await c.check({ force: true });
  await page.locator(".ed-bulk select").selectOption("عيادة");
  await page.waitForTimeout(400);
  assert.ok((await st()).media.every((m) => m.folder === "عيادة"), "both pictures moved to the folder");

  // Delete both: the used crop is refused (with where it is used), the unused original goes.
  await page.locator(".ed-bulk .ed-btn.danger").click();
  await page.locator(".ed-confirm .ed-btn.danger").click();
  await page.waitForSelector(".ed-refused");
  const left = (await st()).media;
  assert.equal(left.length, 1, "the unused original was deleted");
  assert.equal(left[0].file, crop.file, "the used crop was kept");
  await page.locator(".ed-media-item").first().locator(".ed-media-pick").click();
  await snap("media-delete-refused-while-used");

  // Remove the image from the page, save, delete again: it works and the storage drops.
  await page.locator(".ed-dialog-card.media .ed-dialog-head .ed-iconbtn[aria-label='إغلاق']").click();
  await page.locator(".ed-tabbar button", { hasText: "بناء" }).click();
  await page.evaluate((url) => {
    const s = window.__synapseEditor.state();
    const find = (list) => { for (const x of list) { if (x.type === "image" && x.props?.src === url) return x.id; const r = find(x.children ?? []); if (r) return r; } return null; };
    window.__pickId = find(s.working[s.pageId].sections);
  }, crop.url);
  const imgId = await page.evaluate(() => window.__pickId);
  assert.ok(imgId, "image node found");
  await page.frameLocator("iframe.ed-frame").locator(`.i-${imgId}`).click();
  await page.keyboard.press("Delete");
  await saved();
  assert.ok(!(await st()).draft.includes(crop.url), "the picture is off the page");
  await page.locator(".ed-tabbar button", { hasText: "الإعدادات" }).click();
  await page.locator(".ed-btn", { hasText: "مكتبة الصور" }).click();
  await page.locator(".ed-media-item").first().locator(".ed-media-pick").click();
  await page.locator(".ed-media-det .ed-btn.danger").click();
  await page.locator(".ed-confirm .ed-btn.danger").click();
  await page.waitForFunction(() => window.__synapseEditor.state().bundle.media.length === 0, null, { timeout: 10000 });
  const after = (await page.evaluate(() => fetch("/_admin/storage", { headers: { "x-csrf": "dev" } }).then((r) => r.json()))).total;
  assert.ok(after < before, `storage dropped (${before} → ${after})`);
  await snap("media-deleted-storage-dropped");
  await page.locator(".ed-dialog-card.media .ed-dialog-head .ed-iconbtn[aria-label='إغلاق']").click();
  await page.locator(".ed-tabbar button", { hasText: "بناء" }).click();
  console.log("media: ok", { before, after });
}


// ------------------------------------------------------------------------------------------------ library and blocks
if (step("library")) {
  await page.locator(".ed-quiet button", { hasText: "سكشنات جاهزة" }).click();
  await page.waitForSelector(".ed-lib-group .ed-card");
  await page.waitForTimeout(800);
  await snap("library-by-purpose");
  const before = (await st()).sections;
  await page.locator(".ed-left select").filter({ has: page.locator('option[value="noir"]') }).first().selectOption("");
  for (const [q, name] of [["أسعار", "قائمة أسعار جريئة"], ["spotlight", "الطبيب في الضوء"], ["بنتو", "الخدمات بنتو بكارت مميز"]]) {
    await page.locator(".ed-left .ed-search input").fill(q);
    await page.waitForTimeout(250);
    await page.locator(".ed-card", { hasText: name }).first().locator(".ed-btn.sm").click();
    await page.waitForTimeout(300);
  }
  assert.equal((await st()).sections, before + 3, "three library sections inserted by search");
  await page.locator(".ed-left .ed-search input").fill("علاج طبيعي");
  await page.waitForTimeout(400);
  await snap("library-search-physio");
  await page.locator(".ed-left .ed-search input").fill("");

  // Save the last section as a block, then reuse it on another page from «بلوكاتي».
  const s1 = await st();
  const lastId = await page.evaluate(() => { const s = window.__synapseEditor.state(); const l = s.working[s.pageId].sections; return l[l.length - 1].id; });
  await page.evaluate((id) => window.__synapseEditor.setState({ selected: [id] }), lastId);
  await page.waitForTimeout(200);
  await page.locator(".ed-tabs [role=tab]", { hasText: "متقدم" }).first().click();
  await page.locator(".ed-btn", { hasText: "احفظ كبلوك" }).first().click();
  await page.locator(".ed-dialog-card.narrow input").fill("خطوات الزيارة");
  await page.locator(".ed-dialog-card.narrow .ed-btn.primary").click();
  await page.waitForTimeout(500);
  await page.evaluate(() => window.__synapseEditor.setState({ left: "blocks" }));
  await page.waitForSelector(".ed-block .ed-card");
  const other = s1.pages.find((p) => p.slug !== "");
  const otherBefore = await page.evaluate((id) => window.__synapseEditor.state().working[id].sections.length, other.id);
  await page.locator(".ed-block").first().locator("select").selectOption(other.id);
  await page.waitForTimeout(400);
  const otherAfter = await page.evaluate((id) => window.__synapseEditor.state().working[id].sections.length, other.id);
  assert.equal(otherAfter, otherBefore + 1, "the block was added to another page");
  await snap("blocks-reuse-on-other-page");
  await saved();
  console.log("library: ok");
}

// ------------------------------------------------------------------------------------------------ page templates
if (step("pages")) {
  await page.locator(".ed-tabbar button", { hasText: "الصفحات" }).click();
  await page.waitForSelector(".ed-ptpl-item");
  const n0 = (await st()).pages.length;
  await page.locator(".ed-ptpl-item", { hasText: "هبوط — عرض تبييض (أتيليه)" }).locator(".ed-btn").click();
  await page.waitForFunction((n) => window.__synapseEditor.state().bundle.pages.length === n + 1, n0, { timeout: 10000 });
  await page.waitForTimeout(800);
  await snap("page-template-packages");
  console.log("page templates: ok");
}

// ------------------------------------------------------------------------------------------------ history
if (step("history")) {
  await page.locator(".ed-tabbar button", { hasText: "بناء" }).click();
  await page.evaluate(() => { const s = window.__synapseEditor.state(); window.__synapseEditor.setState({ pageId: s.bundle.pages.find((p) => p.slug === "").id, selected: [] }); });
  await page.waitForTimeout(400);
  await saved();
  const start = (await st()).sections;
  await page.locator(".ed-iconbtn[aria-label='السجل']").click();
  await page.waitForSelector(".ed-dialog-card.history");
  await page.locator(".ed-dialog-card.history input").fill("قبل التعديل الكبير");
  await page.locator(".ed-dialog-card.history .ed-btn.primary", { hasText: "علامة حفظ" }).click();
  await page.waitForSelector(".ed-hist", { hasText: "قبل التعديل الكبير" });
  await page.locator(".ed-dialog-card.history .ed-iconbtn[aria-label='إغلاق']").click();
  // A change: the first two sections go.
  for (let i = 0; i < 2; i++) {
    const id = await page.evaluate(() => { const s = window.__synapseEditor.state(); return s.working[s.pageId].sections[0].id; });
    await page.evaluate((x) => window.__synapseEditor.setState({ selected: [x] }), id);
    await page.keyboard.press("Delete");
    await page.waitForTimeout(150);
  }
  await saved();
  assert.equal((await st()).sections, start - 2);
  await page.locator(".ed-iconbtn[aria-label='السجل']").click();
  await page.locator(".ed-hist", { hasText: "قبل التعديل الكبير" }).click();
  await page.waitForTimeout(900);
  await snap("history-compare-checkpoint");
  await page.locator(".ed-hist", { hasText: "#3" }).click();
  await page.waitForTimeout(700);
  await snap("history-compare-published-3");
  await page.locator(".ed-hist", { hasText: "قبل التعديل الكبير" }).click();
  await page.waitForTimeout(500);
  await page.locator(".ed-compare .ed-btn.primary", { hasText: "رجّع المسودة دي" }).click();
  await page.waitForTimeout(500);
  assert.equal((await st()).sections, start, "the checkpoint was restored");
  await saved();
  console.log("history: ok");
}

// ------------------------------------------------------------------------------------------------ polish
if (step("polish")) {
  await page.locator(".ed-tabbar button", { hasText: "بناء" }).click();
  await page.evaluate(() => window.__synapseEditor.setState({ left: "library", selected: [] }));
  // Spec 026: designs are per theme (the picker opens on the site's theme); show all, insert the Atelier hero.
  await page.locator(".ed-left select").filter({ has: page.locator('option[value="noir"]') }).first().selectOption("");
  await page.locator(".ed-left .ed-search input").fill("قوس");
  await page.locator(".ed-card", { hasText: "هيرو تحريري بصورة مقوّسة" }).first().locator(".ed-btn.sm").click();
  await page.waitForTimeout(600);
  // Its Unsplash starter photo is hotlinked and marked on the canvas, and the checks before publish list it.
  assert.ok(await page.frameLocator("iframe.ed-frame").locator('[data-ed-stock] img[src^="https://images.unsplash.com/"]').count() > 0, "starter photo on the canvas");
  await page.evaluate(() => window.__synapseEditor.setState({ selected: [] }));
  await page.waitForTimeout(300);
  assert.ok(await page.locator(".ed-right", { hasText: "صورة مبدئية من Unsplash" }).count() > 0, "checks before publish list starter photos");
  const card = await page.evaluate(() => {
    const s = window.__synapseEditor.state();
    const all = []; const walk = (l) => { for (const n of l) { all.push(n); walk(n.children ?? []); } };
    walk(s.working[s.pageId].sections);
    return all.filter((n) => n.type === "eyebrow").pop().id;
  });
  const h3 = page.frameLocator("iframe.ed-frame").locator(`.i-${card}`);
  await h3.scrollIntoViewIfNeeded();
  await h3.dblclick();
  await page.keyboard.press("Control+A");
  await page.keyboard.type("زمالات دولية");
  await page.keyboard.press("Enter");
  await page.waitForTimeout(400);
  const title = await page.evaluate((id) => {
    const s = window.__synapseEditor.state();
    const all = []; const walk = (l) => { for (const n of l) { all.push(n); walk(n.children ?? []); } };
    walk(s.working[s.pageId].sections);
    return all.find((n) => n.id === id).props.text.ar;
  }, card);
  assert.equal(title, "زمالات دولية", "eyebrow edited in place");
  await snap("inline-eyebrow");
  // Keyboard: Ctrl+K focuses the element search; arrows move between tiles; "?" opens the help.
  await page.evaluate(() => window.__synapseEditor.setState({ selected: [] }));
  await page.locator("body").click({ position: { x: 700, y: 30 } }).catch(() => null);
  await page.keyboard.press("Control+k");
  await page.waitForTimeout(200);
  assert.ok(await page.evaluate(() => document.activeElement?.closest(".ed-search") !== null), "Ctrl+K focuses the search");
  await page.locator(".ed-tile").first().focus();
  await page.keyboard.press("ArrowDown");
  assert.ok(await page.evaluate(() => document.activeElement?.classList.contains("ed-tile") && document.activeElement !== document.querySelector(".ed-tile")), "arrows move between tiles");
  await page.locator(".ed-tile").first().focus();
  await page.evaluate(() => document.activeElement.blur());
  await page.keyboard.press("Shift+Slash");
  await page.waitForSelector(".ed-dialog-card.help");
  await snap("help-whats-new-shortcuts");
  await page.keyboard.press("Escape");
  await saved();
  console.log("polish: ok");
}

// ------------------------------------------------------------------------------------------------ AI
if (step("ai")) {
  await page.locator(".ed-tabbar button", { hasText: "بناء" }).click();
  await page.evaluate(() => window.__synapseEditor.setState({ left: "palette", selected: [] }));
  const before = (await st()).sections;
  await page.locator(".ed-quiet button", { hasText: "ابنيلي صفحة كاملة" }).click();
  await page.waitForSelector(".ed-ai-form textarea");
  await page.locator(".ed-ai-form textarea").fill("صفحة هبوط لعرض تبييض الأسنان لشهر ديسمبر: حجز سريع، خطوات، أسئلة");
  await page.locator(".ed-ai-form .ed-btn.ai").click();
  await page.waitForSelector(".ed-ai-var .ed-thumb", { timeout: 20000 });
  await page.waitForTimeout(1200);
  await snap("ai-full-page-stubbed");
  await page.locator(".ed-ai-var .ed-btn.primary").click();
  await page.waitForTimeout(500);
  assert.equal((await st()).sections, before + 4, "four designed sections added from one brief");
  // «غيّر ستايل السكشن ده» and «اعمل نسخة للموبايل أحسن» on the last section: styles only.
  const last = await page.evaluate(() => { const s = window.__synapseEditor.state(); const l = s.working[s.pageId].sections; return l[l.length - 1]; });
  await page.evaluate((id) => window.__synapseEditor.setState({ selected: [id] }), last.id);
  await page.locator(".ed-tabs [role=tab]", { hasText: "المحتوى" }).click();
  await page.locator(".ed-restyle input").fill("أفخم بخلفية متدرجة غامقة");
  await page.locator(".ed-restyle .ed-btn", { hasText: "غيّر ستايل السكشن ده" }).click();
  await page.waitForTimeout(1500);
  const after = await page.evaluate((id) => window.__synapseEditor.state().working[window.__synapseEditor.state().pageId].sections.find((x) => x.id === id), last.id);
  assert.equal(after.props.tone, "dark", "restyled");
  const texts = (n) => JSON.stringify(n).match(/"(ar|en)":"[^"]*"/g).join("|");
  assert.equal(texts(after), texts(last), "texts kept");
  await page.locator(".ed-restyle .ed-btn", { hasText: "اعمل نسخة للموبايل أحسن" }).click();
  await page.waitForTimeout(1500);
  const mob = await page.evaluate((id) => window.__synapseEditor.state().working[window.__synapseEditor.state().pageId].sections.find((x) => x.id === id), last.id);
  assert.deepEqual(mob.style.desktop, after.style.desktop, "desktop untouched by the phone version");
  assert.equal(mob.style.phone.pt, 7);
  await snap("ai-restyled-section");
  await saved();
  console.log("ai: ok");
}

// ------------------------------------------------------------------------------------------------ app picker bridge
if (step("hostpick")) {
  // The editor as the app shows it: a fake flutter_inappwebview bridge that announces caps.pick and answers a pick with
  // the fixture photo in base64 pieces, exactly as WebFilePicker.messages cuts them (Dart). Any activation of a file
  // input (click event, input.click(), showPicker, a file chooser) is recorded and fails the step.
  const jpg = readFileSync(join(here, "../fixtures/photo_wide.jpg"));
  const CHUNK = 30 * 1024; // smaller than the app's 384 KiB, so the photo comes in several pieces
  const pieces = [];
  for (let seq = 0, n = Math.ceil(jpg.length / CHUNK); seq < n; seq++) {
    pieces.push({ type: "picked", index: 0, total: 1, name: "photo_wide.jpg", mime: "image/jpeg", size: jpg.length, seq, chunks: n,
      last: seq === n - 1, skipped: 0, chunk: jpg.subarray(seq * CHUNK, (seq + 1) * CHUNK).toString("base64") });
  }
  const hp = await browser.newPage({ viewport: { width: 1440, height: 900 } });
  hp.on("pageerror", (e) => errors.push(e.message));
  let choosers = 0;
  hp.on("filechooser", () => choosers++);
  await hp.addInitScript((pieces) => {
    const log = (window.__hostLog = { calls: [], fileInputs: 0 });
    document.addEventListener("click", (e) => { if (e.target instanceof HTMLInputElement && e.target.type === "file") log.fileInputs++; }, true);
    const click = HTMLInputElement.prototype.click;
    HTMLInputElement.prototype.click = function () { if (this.type === "file") log.fileInputs++; return click.call(this); };
    const show = HTMLInputElement.prototype.showPicker;
    if (show) HTMLInputElement.prototype.showPicker = function () { if (this.type === "file") log.fileInputs++; return show.call(this); };
    window.flutter_inappwebview = {
      callHandler(name, msg) {
        log.calls.push({ name, msg });
        if (msg.type === "ready") setTimeout(() => window.synapseEditorHost({ type: "host", v: 1, caps: { pick: true, maxBytes: 26214400, maxFiles: 12 }, platform: "macos" }), 0);
        if (msg.type === "pick") {
          (async () => {
            for (const p of pieces) {
              await new Promise((r) => setTimeout(r, 5));
              window.synapseEditorHost({ ...p, id: msg.id });
            }
          })();
          return Promise.resolve({ accepted: true });
        }
        return Promise.resolve(null);
      },
    };
  }, pieces);
  await hp.goto(`${BASE}/_editor/`);
  await hp.waitForSelector(".ed-tile");
  await hp.waitForFunction(() => window.__hostLog.calls.some((c) => c.msg.type === "ready"));
  const before = await hp.evaluate(() => window.__synapseEditor.state().bundle.media.length);
  await hp.evaluate(() => window.__synapseEditor.setState({ dialog: "media", mediaPick: null }));
  await hp.waitForSelector(".ed-dialog-card.media");
  await hp.locator(".ed-dialog-card.media .ed-upload").click();
  await hp.waitForFunction((n) => window.__synapseEditor.state().bundle.media.length > n, before, { timeout: 20000 });
  const media = await hp.evaluate(() => window.__synapseEditor.state().bundle.media);
  const log = await hp.evaluate(() => window.__hostLog);
  const pick = log.calls.find((c) => c.msg.type === "pick");
  assert.ok(pick, "the editor asked the app to pick");
  assert.equal(pick.name, "synapseEditor");
  assert.deepEqual(pick.msg.accept, ["image/jpeg", "image/png", "image/webp"]);
  assert.equal(pick.msg.multiple, true);
  assert.equal(log.fileInputs, 0, "no <input type=file> activated inside the app");
  assert.equal(choosers, 0, "no file chooser opened inside the app");
  assert.equal(await hp.locator("input[type=file]").count(), 0, "no file input in the editor's page");
  assert.ok(media[0].width >= 1000 && /\.webp$/.test(media[0].file), "uploaded as WebP through the normal pipeline");
  await hp.waitForFunction(() => window.__synapseEditor.state().bundle.media[0]?.variants?.length === 3, null, { timeout: 20000 });
  await hp.screenshot({ path: `${OUT}/c${String(++n).padStart(2, "0")}-host-picked.png` });
  await hp.close();
  console.log("hostpick: ok", pieces.length, "pieces");
}

// ------------------------------------------------------------------------------------------------ app file guard
if (step("guard")) {
  // The Dart guard script on a plain page: a click on a file input (or input.click()) never opens a chooser; the app's
  // answer fills the input and fires change.
  const dart = readFileSync(join(here, "../../../lib/core/widgets/app_web_view_guard.dart"), "utf8");
  const script = dart.split("static const String script = r'''")[1].split("''';")[0];
  const gp = await browser.newPage();
  let choosers = 0;
  gp.on("filechooser", () => choosers++);
  gp.on("pageerror", (e) => errors.push(e.message));
  await gp.addInitScript(() => {
    window.__guardLog = [];
    window.flutter_inappwebview = {
      callHandler(name, msg) {
        window.__guardLog.push({ name, msg });
        setTimeout(() => window.__synapseHostFiles({ type: "picked", id: msg.id, index: 0, total: 1, name: "a.png", mime: "image/png",
          size: 3, seq: 0, chunks: 1, last: true, skipped: 0, chunk: btoa("\x01\x02\x03") }), 10);
        return Promise.resolve({ accepted: true });
      },
    };
  });
  await gp.addInitScript(script);
  // A real navigation (init scripts do not run on setContent's about:blank), as a page in the app's web view.
  await gp.route("https://guard.test/", (r) => r.fulfill({ contentType: "text/html", body: `<label for=f>pick</label><input id=f type=file accept="image/png" multiple><button id=b>js</button>
    <script>window.changes = []; f.addEventListener("change", () => changes.push([...f.files].map((x) => x.name + ":" + x.size + ":" + x.type)));
    b.onclick = () => { const i = document.createElement("input"); i.type = "file"; i.onchange = () => changes.push(["detached:" + i.files.length]); i.click(); };</script>` }));
  await gp.goto("https://guard.test/");
  await gp.locator("label").click();
  await gp.waitForFunction(() => window.changes.length === 1);
  await gp.locator("#b").click();
  await gp.waitForFunction(() => window.changes.length === 2);
  const out = await gp.evaluate(() => ({ changes: window.changes, log: window.__guardLog }));
  assert.deepEqual(out.changes, [["a.png:3:image/png"], ["detached:1"]]);
  assert.equal(out.log[0].name, "synapseFiles");
  assert.deepEqual([out.log[0].msg.type, out.log[0].msg.accept, out.log[0].msg.multiple], ["pick", ["image/png"], true]);
  assert.equal(choosers, 0, "the guard never lets the web view's chooser open");
  await gp.close();
  console.log("guard: ok");
}

{
  assert.deepEqual(errors, [], "no page errors");
  await browser.close();
  console.log("phase C browser run: ok");
}
