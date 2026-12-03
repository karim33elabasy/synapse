// The Clinical booking-first hero with online booking ON (serve.mjs stub): the card shows live day chips at once with
// the first day chosen and its time chips, another day shows its own, and name + phone + submit completes a booking (the stub records it). Desktop 1440 and
// phone 390. Screenshots (card loaded, card done) land in <out>/booking-hero-<w>-{days,done}.png.
//   deno run -A tools/render_all.ts <dir>/site && PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/booking_hero.mjs <dir>
import { join } from "node:path";
import { chromium } from "/opt/node-tools/node_modules/playwright/index.mjs";
import { flatUnsplash, serve } from "./serve.mjs";

const OUT = process.argv[2] ?? "/tmp/responsive";
const SITE = process.argv[3] ?? "clinical_home";
const srv = serve(join(OUT, "site"));
srv.state.site = SITE;
const browser = await chromium.launch();
const fail = (m) => { console.error("booking_hero:", m); process.exitCode = 1; };
for (const w of [1440, 768, 390]) {
  const phone = w < 640;
  const ctx = await browser.newContext({ viewport: { width: w, height: phone ? 844 : 900 }, deviceScaleFactor: phone ? 2 : 1, isMobile: phone, hasTouch: phone, locale: "ar-EG" });
  const page = await ctx.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push(String(e)));
  await flatUnsplash(page);
  await page.goto(`http://localhost:${srv.port()}/`, { waitUntil: "load" });
  await page.evaluate(() => document.fonts.ready);
  const card = page.locator("[data-syn-booking]").first();
  // Live day chips in the first screen of the hero.
  const day = card.locator('[data-step="day"] .chip');
  await day.first().waitFor({ timeout: 5000 });
  const days = await day.count();
  if (days < 5) fail(`${w}: ${days} day chips`);
  // Fix round P0-7 (the mock): five day chips shown at a time (a pager for the rest), clean selects, a title.
  const shownDays = await card.locator('[data-step="day"] .chip:visible').count();
  if (shownDays !== 5) fail(`${w}: ${shownDays} day chips shown (want 5)`);
  const opts = await card.locator("select option").allTextContents();
  if (opts.some((o) => /[-—–]\s*$/.test(o.trim()))) fail(`${w}: a select option ends with a dash: ${opts.join(" | ")}`);
  if (!(await page.locator(".bk-compact .bk-hd h2").first().textContent())?.includes("احجز زيارتك")) fail(`${w}: no card title`);
  const box = await day.first().boundingBox();
  if (w >= 1024 && box && box.y > 900) fail(`${w}: day chips below the first screen (${Math.round(box.y)})`);
  // The first open day is chosen on load: its time chips show without a tap.
  const time = card.locator('[data-step="slot"] .chip');
  await time.first().waitFor({ timeout: 5000 });
  if (!(await day.first().locator("input").isChecked())) fail(`${w}: first day not chosen`);
  await card.scrollIntoViewIfNeeded();
  await page.waitForTimeout(300);
  await page.screenshot({ path: join(OUT, `booking-hero-${w}-days.png`) });
  await day.nth(1).click();
  await time.first().waitFor({ timeout: 5000 });
  const times = await time.count();
  if (times < 4) fail(`${w}: ${times} time chips`);
  const go = card.locator(".bk-go");
  if (!(await go.isDisabled())) fail(`${w}: confirm enabled before a time is picked`);
  const gb = await go.boundingBox(), cb = await card.boundingBox();
  if (gb && cb && gb.width < cb.width - 4) fail(`${w}: confirm not full width (${gb.width} of ${cb.width})`);
  await time.nth(2).click();
  if (await go.isDisabled()) fail(`${w}: confirm still disabled after a time`);
  await page.screenshot({ path: join(OUT, `booking-hero-${w}-picked.png`) });
  await go.click();
  await card.locator('input[name="name"]').fill("منى أحمد");
  await card.locator('input[name="phone"]').fill("01001234567");
  const before = srv.state.booked.length;
  await card.locator('form.bk-form button[type="submit"]').click();
  await card.locator(".bk-done").waitFor({ timeout: 5000 });
  const doneText = await card.locator(".bk-done").textContent();
  if (/تم الحجز/.test(doneText) && /هنأكد|ستتصل/.test(doneText)) fail(`${w}: contradictory success copy: ${doneText}`);
  const sent = srv.state.booked[before];
  if (!sent || !sent.day || !sent.time || sent.phone !== "+201001234567") fail(`${w}: booking not sent as expected ${JSON.stringify(sent)}`);
  await card.scrollIntoViewIfNeeded();
  await page.screenshot({ path: join(OUT, `booking-hero-${w}-done.png`) });
  if (errors.length) fail(`${w}: page errors ${errors.join("; ")}`);
  console.log(`booking_hero @${w}: ${days} days, ${times} times, booked ${sent?.day} ${sent?.time}`);
  await ctx.close();
}
// Fix round 4 (CRITIQUE4 P1-8): the full booking card (Warm home) on a phone and a tablet — a resting rail, one doctor
// row per line in a narrow card, five days at a time, at most eight times before «more», and once booked no Latin
// «WhatsApp» on the Arabic confirmation and no floating WhatsApp prompt over it.
srv.state.site = "warm_home";
for (const w of [768, 390]) {
  const ctx = await browser.newContext({ viewport: { width: w, height: 900 }, locale: "ar-EG" });
  const page = await ctx.newPage();
  await page.goto(`http://localhost:${srv.port()}/`, { waitUntil: "load" });
  const card = page.locator("[data-syn-booking]").first();
  const rows = card.locator('[data-step="doctor"] .chip');
  await rows.first().waitFor({ timeout: 5000 });
  if (!(await card.locator(".bk-rail li.now").count())) fail(`full ${w}: no resting rail`);
  const [r0, r1] = [await rows.nth(0).boundingBox(), await rows.nth(1).boundingBox()];
  const cw = (await card.boundingBox()).width;
  if (cw < 576 && r0 && r1 && Math.abs(r0.y - r1.y) < 4) fail(`full ${w}: doctor rows side by side in a ${Math.round(cw)} px card`);
  await rows.first().click();
  const day = card.locator('[data-step="day"] .chip');
  await day.first().waitFor({ timeout: 5000 });
  const shown = await card.locator('[data-step="day"] .chip:visible').count();
  if (shown > 5) fail(`full ${w}: ${shown} day chips shown`);
  await day.first().click();
  const time = card.locator('[data-step="slot"] .chip');
  await time.first().waitFor({ timeout: 5000 });
  const tshown = await card.locator('[data-step="slot"] .chip:visible').count();
  if (tshown > 8) fail(`full ${w}: ${tshown} times shown`);
  await time.first().click();
  await card.locator('input[name="name"]').fill("منى أحمد");
  await card.locator('input[name="phone"]').fill("01001234567");
  await card.locator('form.bk-form button[type="submit"]').click();
  await card.locator(".bk-done").waitFor({ timeout: 5000 });
  if (/WhatsApp/.test(await card.locator(".bk-done").textContent())) fail(`full ${w}: Latin «WhatsApp» on the Arabic confirmation`);
  if (await page.locator(".wa-fab").isVisible()) fail(`full ${w}: the floating WhatsApp prompt still shows after booking`);
  console.log(`booking full @${w}: ${shown} days, ${tshown} times shown, booked`);
  await ctx.close();
}
await browser.close();
srv.close();
if (!process.exitCode) console.log("booking_hero: ok");
