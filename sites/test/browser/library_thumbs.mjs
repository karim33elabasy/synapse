// Library thumbnails (spec 025 T203): every ready section drawn alone by the renderer (fixture clinic, desktop width,
// empty picture slots shown as soft placeholders, sample reviews only in the picture) and saved as a 640 px WebP for
// R2 `platform/library/<key>.webp` (platform files, not in any clinic's quota). Then a contact sheet of all of them.
// Run after the fixture server (`node editor/dev.ts`):
//   PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/library_thumbs.mjs <outdir>
// then restart the fixture with THUMBS_DIR=<outdir> for the editor to show them, and upload with
//   wrangler r2 object put synapse-sites/platform/library/<key>.webp --file <outdir>/<key>.webp --remote
import { execFileSync } from "node:child_process";
import { mkdirSync } from "node:fs";
import { chromium } from "/opt/node-tools/node_modules/playwright/index.mjs";

const BASE = process.env.EDITOR_URL ?? "http://localhost:8787";
const OUT = process.argv[2] ?? "/tmp/library-thumbs";
mkdirSync(OUT, { recursive: true });
const rows = await (await fetch(`${BASE}/_admin/library`, { headers: { "x-csrf": "dev" } })).json();
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1280, height: 800 } });
for (const r of rows) {
  await page.goto(`${BASE}/_thumb/${r.key}`);
  await page.waitForLoadState("networkidle");
  const h = Math.min(1100, await page.evaluate(() => document.body.scrollHeight));
  const png = `${OUT}/${r.key}.png`;
  await page.screenshot({ path: png, clip: { x: 0, y: 0, width: 1280, height: Math.max(h, 200) } });
  execFileSync("python3", ["-I", "-c", "import sys\nfrom PIL import Image\nim=Image.open(sys.argv[1]).convert('RGB')\nw=640\nim=im.resize((w,round(im.height*w/im.width)),Image.LANCZOS)\nim.save(sys.argv[2],'WEBP',quality=78,method=6)", png, `${OUT}/${r.key}.webp`]);
  console.log("thumb", r.key, h);
}
await browser.close();
console.log(`${rows.length} thumbnails in ${OUT}`);
