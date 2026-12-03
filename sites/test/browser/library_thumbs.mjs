// Library thumbnails (spec 025 T203; spec 026: per theme): every ready section drawn alone by the renderer at 1200 px
// in its own theme (the design's `theme`: atelier / clinical / warm / bold / noir; a design without one in the
// platform's neutral palette) (fixture clinic data, platform sample pictures, sample reviews only in the picture), then
// ONLY the section's own box is kept (its real aspect ratio; a very tall one is cut at 1.3 × its width with a soft
// fade) and saved as a 640 px WebP for R2 `platform/library/<key>.webp` (platform files, not in any clinic's quota).
// Then a contact sheet of all of them (1440 px wide). Run after the fixture server (`node editor/dev.ts`):
//   PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/library_thumbs.mjs <outdir> [theme,theme…]
// (the optional list limits the run to designs of those themes, e.g. `noir,atelier` after their library changed)
// then restart the fixture with THUMBS_DIR=<outdir> for the editor to show them, and upload each with
//   wrangler r2 object put synapse-sites/platform/library/<key>.webp --file <outdir>/<key>.webp --content-type image/webp --remote
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { mkdirSync } from "node:fs";
import { chromium } from "/opt/node-tools/node_modules/playwright/index.mjs";

const BASE = process.env.EDITOR_URL ?? "http://localhost:8787";
const OUT = process.argv[2] ?? "/tmp/library-thumbs";
const WIDTH = 1200;
const MAX_H = Math.round(WIDTH * 1.3);
mkdirSync(OUT, { recursive: true });

// Cut to the box, cap the height with a fade into the colour at the cut, resize to 640 px, WebP.
const PY = `import sys
from PIL import Image
src, dst, cut = sys.argv[1], sys.argv[2], sys.argv[3] == "1"
im = Image.open(src).convert("RGB")
if cut:
    fade = 220
    row = im.crop((0, im.height - 2, im.width, im.height)).resize((1, 1), Image.BOX).getpixel((0, 0))
    solid = Image.new("RGB", (im.width, fade), row)
    mask = Image.linear_gradient("L").resize((im.width, fade))
    part = im.crop((0, im.height - fade, im.width, im.height))
    im.paste(Image.composite(solid, part, mask), (0, im.height - fade))
w = 640
im = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
im.save(dst, "WEBP", quality=80, method=6)
print(im.width, im.height)`;

const ONLY = process.argv[3]?.split(",").filter(Boolean);
const all = await (await fetch(`${BASE}/_admin/library`, { headers: { "x-csrf": "dev" } })).json();
assert(all.length >= 50, `${all.length} designs`);
const rows = ONLY ? all.filter((r) => ONLY.includes(r.theme)) : all;
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: WIDTH, height: 900 } });
for (const r of rows) {
  await page.goto(`${BASE}/_thumb/${r.key}`);
  await page.waitForLoadState("networkidle");
  await page.evaluate(() => document.fonts.ready);
  const box = await page.evaluate(() => {
    const t = document.getElementById("thumb");
    const b = t.getBoundingClientRect();
    // An overlay header (absolute, over the hero) leaves the box empty: take what its children draw.
    let bottom = b.bottom;
    if (b.height <= 40) for (const el of t.querySelectorAll("*")) bottom = Math.max(bottom, el.getBoundingClientRect().bottom);
    return { y: Math.round(b.top + scrollY), h: Math.round(bottom - b.top) };
  });
  assert(box.h > 40, `${r.key}: nothing drawn`);
  const h = Math.min(box.h, MAX_H);
  await page.setViewportSize({ width: WIDTH, height: Math.max(900, box.y + h) });
  const png = `${OUT}/${r.key}.png`;
  await page.screenshot({ path: png, clip: { x: 0, y: box.y, width: WIDTH, height: h } });
  const size = execFileSync("python3", ["-I", "-c", PY, png, `${OUT}/${r.key}.webp`, box.h > MAX_H ? "1" : "0"]).toString().trim();
  await page.setViewportSize({ width: WIDTH, height: 900 });
  console.log("thumb", r.key, box.h, box.h > MAX_H ? "cut" : "", size);
}
// The contact sheet: every thumbnail with its name, purpose and style family (masonry, 1440 px).
const sheet = await browser.newPage({ viewport: { width: 1440, height: 1000 } });
await sheet.goto(`${BASE}/_thumbs`);
await sheet.waitForLoadState("networkidle");
await sheet.evaluate(() => document.fonts.ready);
await sheet.screenshot({ path: `${OUT}/library-contact-sheet.png`, fullPage: true });
await browser.close();
console.log(`${rows.length} thumbnails and library-contact-sheet.png in ${OUT}`);
