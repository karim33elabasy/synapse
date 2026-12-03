// Renders the Elmagd fixture with each theme's home template into <out>/<theme>/ (and a "no photos" copy without the
// starter photos, and the clinic's own legacy home in Clinical), for the screenshot run (test/browser/design_shots.mjs).
//   deno run -A tools/render_themes.ts <out> [--gaps]   (--gaps: with the doctors' profiles and the proof data)
import { render, THEME_TEMPLATES, validateSite } from "../src/index.ts";
import { DATA as DATA0, siteFor } from "../test/fixtures/elmagd.ts";
import { DATA_GAPS } from "../test/fixtures/gaps.ts";

const DATA = Deno.args.includes("--gaps") ? DATA_GAPS : DATA0;

const out = Deno.args.find((a) => !a.startsWith("--")) ?? "/tmp/design-v3";
const strip = (v: unknown): unknown => {
  if (Array.isArray(v)) return v.map(strip);
  if (v && typeof v === "object") {
    const o: Record<string, unknown> = {};
    for (const [k, x] of Object.entries(v)) if (k !== "stock" && !(k === "alt" && (v as Record<string, unknown>).stock)) o[k] = strip(x);
    return o;
  }
  return v;
};
async function write(dir: string, files: { path: string; body: string }[]) {
  for (const f of files) {
    const p = `${dir}/${f.path}`;
    await Deno.mkdir(p.slice(0, p.lastIndexOf("/")), { recursive: true });
    await Deno.writeTextFile(p, f.body);
  }
}
const site = (pack: string) => ({ subdomain: "elmagd", default_lang: "ar", extra_langs: ["en"], theme: { pack }, settings: { show_prices: true, phone: null, whatsapp: null } });
for (const t of THEME_TEMPLATES) {
  const pack = String(t.theme.pack);
  for (const [name, pages] of [[pack, t.pages], [pack + "-nophoto", strip(structuredClone(t.pages))]] as const) {
    const v = validateSite(site(pack), pages as never);
    if (!v.ok) throw new Error(name + " " + JSON.stringify(v.errors.slice(0, 5)));
    const files = render(site(pack), structuredClone(pages) as never, DATA, { origin: "http://localhost" });
    await write(`${out}/${name}`, files);
    const home = files.find((f) => f.path === "index.html")!;
    const css = files.find((f) => f.path === "assets/site.css")!;
    console.log(name, "html", home.body.length, "css", css.body.length);
  }
}
// The clinic's existing (v1 template) home in the default theme: the migration path.
const legacy = siteFor("general");
await write(`${out}/legacy-clinical`, render({ ...legacy.site, theme: { ...legacy.site.theme } }, legacy.pages, DATA, { origin: "http://localhost" }));
console.log("legacy ok");
