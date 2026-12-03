// Renders every whole-site template (all its pages) and every landing page of the design-language library into
// <out>/<key>/, each with the fixture that fits its vertical (dental: Elmagd; derma / laser / skin: Lamsa; family,
// paediatrics, physio, internal medicine: Al Nada), doctors' profiles and proof filled, no portraits (letter plates).
// Writes <out>/index.json (key, theme, kind, fixture, page paths) and <out>/<key>/_stub.json (doctors, branches,
// services for the booking stub of test/browser/serve.mjs). Used by responsive.mjs and final_shots.mjs.
//   deno run -A tools/render_all.ts <out> [--photos=none] [--thin]
import { heldLanding, PAGE_TEMPLATES, render, THEME_TEMPLATES, validateSite } from "../src/index.ts";
import type { SiteData } from "../src/types.ts";
import { DATA_GAPS } from "../test/fixtures/gaps.ts";
import { DATA_DERMA, DATA_FAMILY, DATA_THIN_DERMA } from "../test/fixtures/verticals.ts";

const out = Deno.args.find((a) => !a.startsWith("--")) ?? "/tmp/design-all";
// --thin (fix round): every site rendered with the thin day-one derma clinic instead (no proof, one doctor, no hours).
const THIN = Deno.args.includes("--thin");
const FIX: Record<string, SiteData> = THIN ? { dental: DATA_THIN_DERMA, derma: DATA_THIN_DERMA, family: DATA_THIN_DERMA } : { dental: DATA_GAPS, derma: DATA_DERMA, family: DATA_FAMILY };
const FAMILY_KEYS = /pediatric|kids|physio|internal|polyclinic|^warm_home$/;
const DERMA_KEYS = /skin|laser|derma/;
const fixtureOf = (key: string, vertical: string | null) =>
  vertical === "derma" || DERMA_KEYS.test(key) ? "derma" : FAMILY_KEYS.test(key) || ["pediatrics", "physio"].includes(vertical ?? "") ? "family" : "dental";

const site = (pack: string) => ({ subdomain: "elmagd", default_lang: "ar", extra_langs: ["en"], theme: { pack }, settings: { show_prices: true } });
async function write(dir: string, files: { path: string; body: string }[]) {
  for (const f of files) {
    const p = `${dir}/${f.path}`;
    await Deno.mkdir(p.slice(0, p.lastIndexOf("/")), { recursive: true });
    await Deno.writeTextFile(p, f.body);
  }
}
const stub = (d: SiteData) => JSON.stringify({ doctors: d.doctors.map((x) => ({ id: x.id, name: x.name, title: x.title, specialty: x.specialty })),
  branches: d.branches.map((b) => ({ id: b.id, name: b.name, address: b.address })), services: d.services.map((v) => ({ id: v.id, name: v.name, price: v.price })), currency: d.currency });

const ADD: Record<string, { name: { ar: string; en: string }; price: number | null; specialty?: { ar: string; en: string } }> = {
  veneers: { name: { ar: "فينير — للسنة", en: "Veneers — per tooth" }, price: 4500, specialty: { ar: "تجميل أسنان", en: "Cosmetic dentistry" } },
  implants: { name: { ar: "زراعة سنة", en: "Single implant" }, price: 18000 },
  whitening: { name: { ar: "تبييض الأسنان", en: "Teeth whitening" }, price: 3500 },
  laser: { name: { ar: "ليزر إزالة الشعر", en: "Laser hair removal" }, price: 350 },
  physio: { name: { ar: "تقييم علاج طبيعي", en: "Physiotherapy assessment" }, price: 450 },
};
const index: { key: string; theme: string; kind: string; fixture: string; pages: string[] }[] = [];
for (const t of THEME_TEMPLATES) {
  const pack = String(t.theme.pack);
  const fx = fixtureOf(t.key, t.vertical);
  const v = validateSite(site(pack), t.pages);
  if (!v.ok) throw new Error(t.key + " " + JSON.stringify(v.errors.slice(0, 5)));
  await write(`${out}/${t.key}`, render(site(pack), structuredClone(t.pages), FIX[fx], { origin: "http://localhost" }));
  await Deno.writeTextFile(`${out}/${t.key}/_stub.json`, stub(FIX[fx]));
  index.push({ key: t.key, theme: pack, kind: "template", fixture: fx, pages: t.pages.map((p) => p.slug ? `/${p.slug}/` : "/") });
}
const homeOf = (pack: string) => THEME_TEMPLATES.find((t) => t.theme.pack === pack)!;
for (const l of PAGE_TEMPLATES) {
  const home = homeOf(l.theme);
  const fx = fixtureOf(l.key, null);
  const pages = [home.pages[0], ...home.pages.filter((p) => p.slug === "privacy"), { slug: l.slug, kind: l.kind, title: l.title, draft: l.draft }];
  const v = validateSite(site(l.theme), pages as never);
  if (!v.ok) throw new Error(l.key + " " + JSON.stringify(v.errors.slice(0, 5)));
  // Fix round 4: a landing for a treatment the fixture clinic does not sell is held back on publish; the render gives
  // that clinic the treatment (one priced service) so every landing is still drawn.
  const held = heldLanding(FIX[fx], l.draft.page);
  const data = held ? { ...FIX[fx], services: [...FIX[fx].services, ...held.map((t) => ({ id: "t-" + t, ...(ADD[t] ?? { name: { ar: t, en: t }, price: null }) }))] } as SiteData : FIX[fx];
  if (held) console.log(`${l.key}: the fixture gets ${held.join(", ")} (held otherwise)`);
  await write(`${out}/${l.key}`, render(site(l.theme), structuredClone(pages) as never, data, { origin: "http://localhost" }));
  await Deno.writeTextFile(`${out}/${l.key}/_stub.json`, stub(data));
  index.push({ key: l.key, theme: l.theme, kind: l.kind, fixture: fx, pages: [`/${l.slug}/`] });
}
await Deno.writeTextFile(`${out}/index.json`, JSON.stringify(index, null, 2));
console.log(`rendered ${index.length} sites, ${index.reduce((n, x) => n + x.pages.length, 0)} pages → ${out}`);
