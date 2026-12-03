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
for (const w of [1440, 390]) {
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
  const box = await day.first().boundingBox();
  if (!phone && box && box.y > 900) fail(`${w}: day chips below the first screen (${Math.round(box.y)})`);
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
  await time.nth(2).click();
  await card.locator('input[name="name"]').fill("منى أحمد");
  await card.locator('input[name="phone"]').fill("01001234567");
  const before = srv.state.booked.length;
  await card.locator('form.bk-form button[type="submit"]').click();
  await card.locator(".bk-done").waitFor({ timeout: 5000 });
  const sent = srv.state.booked[before];
  if (!sent || !sent.day || !sent.time || sent.phone !== "+201001234567") fail(`${w}: booking not sent as expected ${JSON.stringify(sent)}`);
  await card.scrollIntoViewIfNeeded();
  await page.screenshot({ path: join(OUT, `booking-hero-${w}-done.png`) });
  if (errors.length) fail(`${w}: page errors ${errors.join("; ")}`);
  console.log(`booking_hero @${w}: ${days} days, ${times} times, booked ${sent?.day} ${sent?.time}`);
  await ctx.close();
}
await browser.close();
srv.close();
if (!process.exitCode) console.log("booking_hero: ok");
