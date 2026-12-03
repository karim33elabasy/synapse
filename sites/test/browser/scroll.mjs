// Scrolling and menu check (scroll defects S1–S5, 2026-12-03) on the sites of tools/render_all.ts:
//  1. The phone / tablet menu (☰) of every theme's home at 390 and 768: the open sheet covers the whole viewport, its
//     first and last link can be hit (elementFromPoint), the page does not scroll behind it, a link closes it and the
//     page lands on the target below a sticky header, Esc closes it (focus back on ☰), a tap outside closes it.
//  2. No content outside the viewport at 320 → 1920 px in Arabic (RTL) and English (LTR), every page of every site:
//     neither sideways scroll nor content clipped by the body (`overflow-x: clip` hides what runs off the page), except
//     inside a strip that scrolls on purpose.
//  3. Horizontal strips (snap rows, credits) are reachable: a strip that overflows has a visible scrollbar for a mouse
//     and is keyboard-focusable; the photo credits wrap.
//  4. `--editor` (the fixture editor running: `PORT=8799 node editor/dev.ts &`, `EDITOR_URL=http://localhost:8799`):
//     the wheel during a drag scrolls the canvas, the canvas scrolls by itself while a drag holds still near its bottom
//     edge, a finger swipe that starts on a tile scrolls the left panel (and adds nothing), a finger held on a tile
//     still drags, and the wheel over the grey stage beside the frame and over the floating toolbar scrolls the canvas.
//   deno run -A tools/render_all.ts <dir>/site && PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/scroll.mjs <dir> [keys] [--menu-only|--overflow-only]
//   EDITOR_URL=http://localhost:8799 PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/scroll.mjs <dir> --editor
// Writes <dir>/scroll.json; menu screenshots (JPEG) in <dir>/shots/menu-<theme>-<w>.jpg.
import { readFileSync, writeFileSync, mkdirSync, existsSync } from "node:fs";
import { join } from "node:path";
import { chromium } from "/opt/node-tools/node_modules/playwright/index.mjs";
import { flatUnsplash, serve } from "./serve.mjs";

const OUT = process.argv[2] ?? "/tmp/scroll";
const SITE = join(OUT, "site");
const EDITOR = process.argv.includes("--editor");
const INDEX = EDITOR ? [] : JSON.parse(readFileSync(join(SITE, "index.json"), "utf8"));
const ONLY = process.argv.slice(3).find((a) => !a.startsWith("--"))?.split(",");
const MENU = !EDITOR && !process.argv.includes("--overflow-only");
const OVER = !EDITOR && !process.argv.includes("--menu-only");
const WIDTHS = [320, 360, 390, 414, 600, 768, 821, 900, 1024, 1280, 1440, 1920];
const srv = EDITOR ? null : serve(SITE);
const browser = await chromium.launch();
const fails = [];
const report = { menu: {}, overflow: {}, editor: {} };
mkdirSync(join(OUT, "shots"), { recursive: true });
const pick = (x) => !ONLY || ONLY.includes(x.key) || ONLY.includes(x.theme);

// ------------------------------------------------------------------------------------------------ 1. the menu
if (MENU) {
  for (const s of INDEX.filter((x) => x.kind === "template" && /_home$/.test(x.key) && pick(x))) {
    srv.state.site = s.key;
    for (const w of [390, 768]) {
      const H = w < 640 ? 844 : 1024;
      const ctx = await browser.newContext({ viewport: { width: w, height: H }, isMobile: w < 640, hasTouch: true, locale: "ar-EG" });
      const page = await ctx.newPage();
      await flatUnsplash(page);
      const at = `menu ${s.theme} @${w}`;
      const bad = (m) => fails.push(`${at}: ${m}`);
      await page.goto(`http://localhost:${srv.port()}/`, { waitUntil: "load" });
      await page.evaluate(() => document.fonts.ready);
      // Scroll a little first: the sheet must cover the viewport wherever the page is.
      await page.evaluate(() => scrollTo({ top: 600, behavior: "instant" }));
      await page.waitForTimeout(150);
      await page.tap("details.menu summary");
      await page.waitForTimeout(250);
      const y0 = await page.evaluate(() => scrollY);
      const m = await page.evaluate(() => {
        const d = document.querySelector("details.menu");
        const sheet = d?.querySelector(".sheet");
        if (!d?.open || !sheet) return { open: false };
        const b = sheet.getBoundingClientRect();
        const links = [...sheet.querySelectorAll("nav a")];
        const hit = (a) => {
          a.scrollIntoView({ block: "nearest", behavior: "instant" });
          const r = a.getBoundingClientRect();
          const e = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2);
          return !!e && (e === a || a.contains(e));
        };
        // Anything above the sheet at its middle and near its bottom (the dock, a later section)?
        const mid = document.elementFromPoint(innerWidth / 2, innerHeight / 2);
        const low = document.elementFromPoint(innerWidth / 2, innerHeight - 20);
        return { open: true, top: b.top, height: b.height, vh: innerHeight, links: links.length, first: links.length ? hit(links[0]) : false,
          last: links.length ? hit(links[links.length - 1]) : false, midIn: !!mid && sheet.contains(mid), lowIn: !!low && sheet.contains(low) };
      });
      report.menu[`${s.theme}@${w}`] = m;
      if (!m.open) { bad("☰ did not open the sheet"); await ctx.close(); continue; }
      if (m.top > 0.5 || m.height < m.vh - 1) bad(`the sheet is ${Math.round(m.height)} px tall at ${Math.round(m.top)} (viewport ${m.vh})`);
      if (!m.first || !m.last) bad(`menu links cannot be hit (first ${m.first}, last ${m.last})`);
      if (!m.midIn || !m.lowIn) bad("something covers the open sheet (a later section, the dock)");
      await page.screenshot({ path: join(OUT, "shots", `menu-${s.theme}-${w}.jpg`), type: "jpeg", quality: 60 });
      // The page behind does not scroll: a wheel and a swipe over the sheet.
      await page.mouse.move(w / 2, H / 2);
      await page.mouse.wheel(0, 900);
      await page.waitForTimeout(250);
      const y1 = await page.evaluate(() => scrollY);
      if (Math.abs(y1 - y0) > 1) bad(`the page scrolled behind the open sheet (${y0} → ${y1})`);
      // Esc closes, the focus goes back to ☰.
      await page.keyboard.press("Escape");
      await page.waitForTimeout(100);
      const esc = await page.evaluate(() => ({ open: document.querySelector("details.menu").open, focus: document.activeElement?.tagName }));
      if (esc.open) bad("Esc did not close the menu");
      if (esc.focus !== "SUMMARY") bad(`after Esc the focus is on ${esc.focus}, not ☰`);
      // A click outside the sheet closes it (the sheet covers the screen; a script-made click elsewhere stands in).
      await page.tap("details.menu summary");
      await page.waitForTimeout(150);
      await page.evaluate(() => document.querySelector("main")?.click());
      await page.waitForTimeout(100);
      if (await page.evaluate(() => document.querySelector("details.menu").open)) bad("a click outside did not close the menu");
      // A section link closes the sheet and the page lands on its target, below a sticky header.
      await page.evaluate(() => scrollTo({ top: 0, behavior: "instant" }));
      await page.tap("details.menu summary");
      await page.waitForTimeout(200);
      const hrefs = await page.evaluate(() => [...document.querySelectorAll("details.menu .sheet nav a")].map((a) => a.getAttribute("href")));
      const href = hrefs.filter((h) => h?.startsWith("#") && h.length > 1).pop() ?? null;
      if (!href) {
        // A menu of pages: the link opens the page with the menu closed, at its top.
        const to = hrefs.find((h) => h && h !== "/" && !h.startsWith("#"));
        if (!to) bad("no link in the menu");
        else {
          await Promise.all([page.waitForURL((u) => u.pathname !== "/"), page.tap(`details.menu .sheet nav a[href="${to}"]`)]);
          await page.waitForTimeout(300);
          const r = await page.evaluate(() => ({ open: document.querySelector("details.menu")?.open ?? false, y: scrollY, path: location.pathname }));
          report.menu[`${s.theme}@${w}`].link = { href: to, ...r };
          if (r.open || r.y > 1) bad(`${to}: the next page opened with the menu open or scrolled (${JSON.stringify(r)})`);
        }
      } else {
        await page.tap(`details.menu .sheet nav a[href="${href}"]`);
        await page.waitForTimeout(1400);
        const r = await page.evaluate((href) => {
          const t = document.querySelector(href);
          const top = document.querySelector(".sc-hdr");
          const sticky = top && getComputedStyle(top).position === "sticky";
          const hb = sticky ? top.getBoundingClientRect().bottom : 0;
          const tb = t?.getBoundingClientRect();
          return { open: document.querySelector("details.menu").open, hash: location.hash, y: scrollY, hb, tTop: tb?.top ?? null, tBottom: tb?.bottom ?? null, vh: innerHeight, locked: getComputedStyle(document.documentElement).overflow };
        }, href);
        report.menu[`${s.theme}@${w}`].link = { href, ...r };
        if (r.open) bad(`the menu stayed open after tapping ${href}`);
        if (r.tTop === null) bad(`${href}: no target`);
        else if (r.tTop < r.hb - 2 || r.tTop > r.vh * 0.5 || r.y < 1) bad(`${href}: the target is at ${Math.round(r.tTop)} (header bottom ${Math.round(r.hb)}, scrollY ${r.y})`);
        if (r.locked === "hidden") bad("the page is still locked after the menu closed");
      }
      await ctx.close();
    }
    console.log("menu", s.theme, "done");
  }
}

// ------------------------------------------------------------------------------------------------ 2. overflow
if (OVER) {
  const ctx = await browser.newContext({ viewport: { width: 1920, height: 1000 }, hasTouch: false, locale: "ar-EG" });
  const page = await ctx.newPage();
  await flatUnsplash(page);
  for (const s of INDEX.filter(pick)) {
    srv.state.site = s.key;
    const paths = s.pages.flatMap((p) => [p, existsSync(join(SITE, s.key, "en", p)) ? `/en${p}` : null]).filter(Boolean);
    for (const path of paths) {
      await page.setViewportSize({ width: 1920, height: 1000 });
      await page.goto(`http://localhost:${srv.port()}${path}`, { waitUntil: "load" });
      await page.evaluate(() => document.fonts.ready);
      for (const w of WIDTHS) {
        await page.setViewportSize({ width: w, height: 1000 });
        await page.waitForTimeout(40);
        const r = await page.evaluate(() => {
          const vw = document.documentElement.clientWidth;
          const over = document.documentElement.scrollWidth - vw;
          const out = [];
          for (const el of document.querySelectorAll("body *")) {
            const b = el.getBoundingClientRect();
            if (b.width < 2 || b.height < 2 || (b.right <= vw + 1 && b.left >= -1)) continue;
            const cs = getComputedStyle(el);
            if (cs.position === "fixed" || cs.visibility === "hidden" || cs.clipPath.startsWith("inset(50%")) continue;
            if (el.closest("details:not([open]) > :not(summary), [hidden], .skip, .sheet, .hp")) continue;
            // Inside a strip that scrolls on purpose (or a box that clips its art) is fine.
            let p = el.parentElement, ok = false;
            while (p && p !== document.body) {
              const o = getComputedStyle(p).overflowX;
              if (o !== "visible") { const pb = p.getBoundingClientRect(); if (pb.left >= -1 && pb.right <= vw + 1) { ok = true; break; } }
              p = p.parentElement;
            }
            if (ok) continue;
            out.push(`${el.tagName.toLowerCase()}.${String(el.className).split(" ").filter(Boolean).slice(0, 3).join(".")} [${Math.round(b.left)}..${Math.round(b.right)}] "${(el.textContent ?? "").trim().slice(0, 20)}"`);
          }
          // Report only the outermost offenders.
          return { over, out: out.slice(0, 6) };
        });
        if (r.over > 0 || r.out.length) {
          report.overflow[`${s.key}${path}@${w}`] = r;
          fails.push(`overflow ${s.key}${path} @${w}: ${r.over > 0 ? `scrolls sideways by ${r.over}px; ` : ""}${r.out.join(", ")}`);
        }
      }
    }
    console.log("overflow", s.key, Object.keys(report.overflow).filter((k) => k.startsWith(s.key + "/")).length ? "problems" : "ok");
  }
  // 3. Strips: an overflowing strip shows a scrollbar to a mouse and takes the focus; credits wrap.
  for (const s of INDEX.filter((x) => pick(x) && /noir_home|bold_home|warm_pediatrics|clinical_home/.test(x.key))) {
    srv.state.site = s.key;
    for (const w of [390, 768]) {
      await page.setViewportSize({ width: w, height: 1000 });
      await page.goto(`http://localhost:${srv.port()}/`, { waitUntil: "load" });
      await page.waitForTimeout(250);
      const st = await page.evaluate(() => [...document.querySelectorAll(".snap, .snap-m, .snap-row, .e-slides .ss, .photo-credits")].map((el) => {
        const cs = getComputedStyle(el);
        return { cls: String(el.className).slice(0, 40), over: el.scrollWidth > el.clientWidth + 2, bar: cs.scrollbarWidth, tab: el.tabIndex, ws: cs.whiteSpace };
      }));
      for (const x of st) {
        if (x.cls.includes("photo-credits")) { if (x.over || x.ws === "nowrap") fails.push(`strip ${s.key} @${w}: the photo credits do not wrap`); continue; }
        if (!x.over) continue;
        if (x.bar === "none") fails.push(`strip ${s.key} @${w}: ${x.cls} overflows with no scrollbar for a mouse`);
        if (x.tab < 0) fails.push(`strip ${s.key} @${w}: ${x.cls} overflows and cannot take the keyboard focus`);
      }
    }
  }
  await ctx.close();
}

// ------------------------------------------------------------------------------------------------ 4. the editor
if (EDITOR) {
  const BASE = process.env.EDITOR_URL ?? "http://localhost:8799";
  const ctx = await browser.newContext({ viewport: { width: 1440, height: 860 }, hasTouch: true });
  const page = await ctx.newPage();
  const errs = [];
  page.on("pageerror", (e) => errs.push(String(e).slice(0, 200)));
  await page.goto(`${BASE}/_editor/`);
  await page.waitForSelector(".ed-tile", { timeout: 20000 });
  await page.waitForTimeout(1500);
  const cdp = await ctx.newCDPSession(page);
  const fy = () => page.evaluate(() => Math.round(document.querySelector("iframe.ed-frame").contentWindow.scrollY));
  const toTop = () => page.evaluate(() => document.querySelector("iframe.ed-frame").contentWindow.scrollTo(0, 0));
  const box = (sel) => page.evaluate((sel) => { const r = document.querySelector(sel)?.getBoundingClientRect(); return r && { x: r.left, y: r.top, w: r.width, h: r.height }; }, sel);
  const nodes = () => page.evaluate(() => document.querySelector("iframe.ed-frame").contentDocument.querySelectorAll("[class*=' i-']").length);
  const bad = (m) => fails.push(`editor: ${m}`);
  const ed = report.editor;
  const fb = await box(".ed-frame-box");
  // a. The wheel during a drag scrolls the canvas.
  await toTop();
  const tile = await box(".ed-tile");
  await page.mouse.move(tile.x + tile.w / 2, tile.y + tile.h / 2);
  await page.mouse.down();
  await page.mouse.move(tile.x + tile.w / 2 + 30, tile.y + tile.h / 2, { steps: 4 });
  await page.mouse.move(fb.x + fb.w / 2, fb.y + fb.h / 2, { steps: 8 });
  await page.waitForTimeout(150);
  ed.dragging = await page.evaluate(() => document.body.classList.contains("ed-dragging"));
  if (!ed.dragging) bad("the tile drag did not start");
  let y0 = await fy();
  await page.mouse.wheel(0, 500);
  await page.waitForTimeout(300);
  ed.wheelDuringDrag = [y0, await fy()];
  if (!(ed.wheelDuringDrag[1] > y0 + 100)) bad(`the wheel during a drag did not scroll the canvas (${y0} → ${ed.wheelDuringDrag[1]})`);
  // b. Held still near the bottom edge, the canvas keeps scrolling.
  await page.mouse.move(fb.x + fb.w / 2, fb.y + fb.h - 15, { steps: 3 });
  y0 = await fy();
  await page.waitForTimeout(1000);
  ed.edgeHold = [y0, await fy()];
  if (!(ed.edgeHold[1] > y0 + 150)) bad(`holding still near the bottom edge did not scroll the canvas (${y0} → ${ed.edgeHold[1]})`);
  await page.keyboard.press("Escape");
  await page.mouse.up();
  await page.waitForTimeout(200);
  // c. A finger swipe that starts on a tile scrolls the left panel and adds nothing; a held finger still drags.
  const swipe = async (x, y, dy, holdMs = 0) => {
    await cdp.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x, y }] });
    if (holdMs) await page.waitForTimeout(holdMs);
    for (let k = 1; k <= 12; k++) {
      await cdp.send("Input.dispatchTouchEvent", { type: "touchMove", touchPoints: [{ x, y: y - dy * k / 12 }] });
      await page.waitForTimeout(16);
    }
    await cdp.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
    await page.waitForTimeout(600);
  };
  await page.evaluate(() => { document.querySelector(".ed-left-scroll").scrollTop = 0; });
  const n0 = await nodes();
  const t5 = await page.evaluate(() => { const r = document.querySelectorAll(".ed-tile")[4].getBoundingClientRect(); return { x: r.left + r.width / 2, y: r.top + r.height / 2 }; });
  const l0 = await page.evaluate(() => document.querySelector(".ed-left-scroll").scrollTop);
  await swipe(t5.x, t5.y, 220);
  ed.touchSwipe = { from: l0, to: await page.evaluate(() => Math.round(document.querySelector(".ed-left-scroll").scrollTop)), added: (await nodes()) - n0 };
  if (!(ed.touchSwipe.to > l0 + 60)) bad(`a finger swipe on the left panel did not scroll it (${l0} → ${ed.touchSwipe.to})`);
  if (ed.touchSwipe.added !== 0) bad("a finger swipe on a tile added a node");
  // d. The wheel over the grey stage beside the frame scrolls the canvas.
  await toTop();
  const sb = await box(".ed-stage");
  const fb3 = await box(".ed-frame-box");
  const gx = Math.max(sb.x + 2, fb3.x - 8);
  await page.mouse.move(gx, fb3.y + fb3.h / 2);
  ed.gutterHit = await page.evaluate(([x, y]) => String(document.elementFromPoint(x, y)?.className ?? ""), [gx, fb3.y + fb3.h / 2]);
  y0 = await fy();
  await page.mouse.wheel(0, 400);
  await page.waitForTimeout(300);
  ed.wheelStage = [y0, await fy()];
  if (!(ed.wheelStage[1] > y0 + 100)) bad(`the wheel over the stage beside the frame did not scroll the canvas (${y0} → ${ed.wheelStage[1]}, over ${ed.gutterHit})`);
  // e. The wheel over the selected node's floating toolbar scrolls the canvas.
  await toTop();
  await page.mouse.click(fb3.x + fb3.w / 2, fb3.y + Math.min(260, fb3.h / 2));
  await page.waitForTimeout(400);
  const tb = await box(".ed-toolbar");
  if (!tb) bad("no floating toolbar after selecting a node");
  else {
    await page.mouse.move(tb.x + 6, tb.y + tb.h / 2);
    y0 = await fy();
    await page.mouse.wheel(0, 400);
    await page.waitForTimeout(300);
    ed.wheelToolbar = [y0, await fy()];
    if (!(ed.wheelToolbar[1] > y0 + 100)) bad(`the wheel over the floating toolbar did not scroll the canvas (${y0} → ${ed.wheelToolbar[1]})`);
  }
  // f. A finger held still on a tile, then moved onto the canvas, drags it there.
  await page.keyboard.press("Escape");
  await page.evaluate(() => { document.querySelector(".ed-left-scroll").scrollTop = 0; });
  await toTop();
  const t0 = await box(".ed-tile");
  const n1 = await nodes();
  const fb4 = await box(".ed-frame-box");
  await cdp.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x: t0.x + t0.w / 2, y: t0.y + t0.h / 2 }] });
  await page.waitForTimeout(450);
  for (let k = 1; k <= 14; k++) {
    await cdp.send("Input.dispatchTouchEvent", { type: "touchMove", touchPoints: [{ x: t0.x + t0.w / 2 + (fb4.x + fb4.w / 2 - t0.x - t0.w / 2) * k / 14, y: t0.y + t0.h / 2 + (fb4.y + 200 - t0.y - t0.h / 2) * k / 14 }] });
    await page.waitForTimeout(20);
  }
  await cdp.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
  await page.waitForTimeout(800);
  ed.touchHoldDrag = (await nodes()) - n1;
  if (!(ed.touchHoldDrag > 0)) bad("a held finger did not drag a tile onto the canvas");
  if (errs.length) bad(`page errors: ${errs.join(" | ")}`);
  await ctx.close();
  console.log("editor", JSON.stringify(ed));
}

writeFileSync(join(OUT, "scroll.json"), JSON.stringify(report, null, 2));
await browser.close();
srv?.close();
if (fails.length) {
  console.error(fails.join("\n"));
  process.exit(1);
}
console.log("scroll: ok");
