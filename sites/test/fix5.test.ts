// Fix round 5 (fifth design review, CRITIQUE5): a landing publishes only for a clinic that sells its service; a
// service page features a doctor of that service; starter photos never show a face; doctors pages list on phones.
import assert from "node:assert/strict";
import { heldLanding, PAGE_TEMPLATES, render, soldService, THEME_TEMPLATES } from "../src/index.ts";
import type { SiteData } from "../src/types.ts";
import { DATA_GAPS } from "./fixtures/gaps.ts";
import { DATA_DERMA, DATA_FAMILY, DATA_THIN_DERMA } from "./fixtures/verticals.ts";

const site = (pack: string) => ({ subdomain: "hala", default_lang: "ar", extra_langs: [], theme: { pack }, settings: { show_prices: true } });
const FX: Record<string, SiteData> = { dental: DATA_GAPS as unknown as SiteData, derma: DATA_DERMA, family: DATA_FAMILY, thin: DATA_THIN_DERMA };

Deno.test("P0-A: every landing × every fixture clinic publishes exactly when the clinic sells the landing's service", () => {
  // Written out by hand (not derived from the code): where each landing may go live. Every other pair is held.
  const LIVE: Record<string, string[]> = {
    p_atelier_whitening: ["dental"], p_atelier_skin_price: ["derma", "thin"],
    p_clinical_dental_offer: ["dental"], p_clinical_internal_visit: ["family"],
    p_warm_pediatrics_visit: ["family"], p_warm_physio_assessment: ["family"],
    p_bold_whitening: ["dental"], p_bold_implants: ["dental"], p_bold_hollywood: [],
    p_bold_laser: ["derma", "thin"], p_bold_laser_prices: ["derma", "thin"], p_bold_skin: ["derma", "thin"],
    p_noir_hollywood: [], p_noir_laser: ["derma", "thin"],
  };
  const bad: string[] = [];
  for (const l of PAGE_TEMPLATES) {
    const home = THEME_TEMPLATES.find((t) => t.theme.pack === l.theme)!;
    for (const [fn, d] of Object.entries(FX)) {
      const pages = [home.pages[0], { slug: l.slug, kind: l.kind, title: l.title, draft: l.draft }];
      const live = render(site(l.theme) as never, structuredClone(pages) as never, d).some((f) => f.path === `${l.slug}/index.html`);
      const sells = !(l.draft.page as { sells_match?: string })?.sells_match || !!soldService(d, l.draft.page);
      const want = l.key in LIVE ? LIVE[l.key].includes(fn) : true; // thank-you pages sell nothing: always live
      if (live !== want || live !== sells || live === !!heldLanding(d, l.draft.page)) bad.push(`${l.key} × ${fn}: live=${live} want=${want} sells=${sells}`);
    }
  }
  assert.deepEqual(bad, []);
});

Deno.test("P0-B: a service page's spotlight features a doctor of that service, or none", () => {
  const warm = THEME_TEMPLATES.find((t) => t.theme.pack === "warm")!;
  const physio = PAGE_TEMPLATES.find((l) => l.key === "p_warm_physio_assessment")!;
  const pages = [warm.pages[0], { slug: physio.slug, kind: physio.kind, title: physio.title, draft: physio.draft }];
  const html = String(render(site("warm") as never, structuredClone(pages) as never, DATA_FAMILY).find((f) => f.path === `${physio.slug}/index.html`)!.body);
  const spot = [...html.matchAll(/class="dr-spot[^"]*" data-dr="([^"]+)"/g)].map((m) => m[1]);
  assert.deepEqual(spot, ["d2"], "the physiotherapist, never the paediatrician");
  // The same clinic without its physiotherapist: no spotlight at all (never another specialty in its place).
  const noPhysioDr = { ...DATA_FAMILY, doctors: DATA_FAMILY.doctors.filter((d) => d.id !== "d2") };
  const html2 = String(render(site("warm") as never, structuredClone(pages) as never, noPhysioDr).find((f) => f.path === `${physio.slug}/index.html`)!.body);
  assert.doesNotMatch(html2, /class="dr-spot/);
  // Fix round 6 (CRITIQUE6 P1-1): every doctors layout on a service page (the grid too) lists that service's doctors only.
  const kids = PAGE_TEMPLATES.find((l) => l.key === "p_warm_pediatrics_visit")!;
  const kh = String(render(site("warm") as never, structuredClone([warm.pages[0], { slug: kids.slug, kind: kids.kind, title: kids.title, draft: kids.draft }]) as never, DATA_FAMILY).find((f) => f.path === `${kids.slug}/index.html`)!.body);
  assert.deepEqual([...new Set([...(kh.match(/<main[\s\S]*<\/main>/) ?? [""])[0].matchAll(/data-dr="([^"]+)"/g)].map((m) => m[1]))], ["d1"], "the paediatrician only");
});

Deno.test("P1-1: no starter photo with a face anywhere; every library photo slot resolves to a face-free photo in every vertical", async () => {
  const { fitPhoto } = await import("../src/photofit.ts");
  const { VERTICALS } = await import("../src/honesty.ts");
  const rows = (await import("../src/library/starter-photos.json", { with: { type: "json" } })).default.photos as { id: string; url: string; face?: boolean; retired?: string }[];
  const byId = new Map(rows.map((r) => [r.id, r]));
  const byUrl = new Map(rows.map((r) => [r.url.split("/").pop()!, r]));
  const bad: string[] = [];
  // Every slot × vertical (no page context): a face-free, current photo — never «nothing» for want of one.
  const slots = new Set<string>();
  const walk = (n: unknown, th: string) => {
    if (!n || typeof n !== "object") return;
    const st = (n as { stock?: { id?: unknown } }).stock;
    if (st && typeof st.id === "string") slots.add(`${th}|${st.id}`);
    for (const v of Object.values(n)) walk(v, th);
  };
  for (const t of THEME_TEMPLATES) walk(t.pages, String(t.theme.pack));
  for (const l of PAGE_TEMPLATES) walk(l.draft, l.theme);
  for (const k of slots) {
    const [theme, id] = k.split("|");
    for (const v of VERTICALS) {
      const to = fitPhoto(id, { vertical: v, hero: false, theme });
      const r = byId.get(to === undefined ? id : String(to));
      if (!r || r.face || r.retired) bad.push(`${theme} ${id} @${v} → ${to}`);
    }
  }
  // Published: every page and landing of every theme on every fixture shows no face.
  for (const t of THEME_TEMPLATES) for (const [fn, d] of Object.entries(FX)) {
    const sets = [t.pages, ...PAGE_TEMPLATES.filter((l) => l.theme === t.theme.pack).map((l) => [t.pages[0], { slug: l.slug, kind: l.kind, title: l.title, draft: l.draft }])];
    for (const pages of sets) for (const f of render(site(String(t.theme.pack)) as never, structuredClone(pages) as never, d)) {
      for (const m of String(f.body).matchAll(/images\.unsplash\.com\/(photo-[0-9a-f-]+)/g)) if (byUrl.get(m[1])?.face) bad.push(`${t.key} ${fn} ${f.path}: ${byUrl.get(m[1])!.id}`);
    }
  }
  assert.deepEqual([...new Set(bad)].slice(0, 20), []);
});

Deno.test("P1-4: the doctors page lists the doctors on phones (no swipe row); the home teaser keeps it", () => {
  const warm = THEME_TEMPLATES.find((x) => x.theme.pack === "warm")!;
  const files = render(site("warm") as never, structuredClone(warm.pages) as never, DATA_FAMILY);
  const html = (p: string) => String(files.find((f) => f.path === p)!.body);
  assert.match(html("index.html"), /class="dr-(text|grid|rows) dn-\d snap-m"/);
  assert.match(html("doctors/index.html"), /class="dr-(text|grid|rows) dn-\d"/);
  assert.doesNotMatch(html("doctors/index.html"), /snap-m/);
});

Deno.test("P1-5: copy — no «الطبيب المسؤول» on a multi-doctor clinic, Bold FAQ questions name their subject, one Warm doctors heading", () => {
  const strip = (h: string) => h.replace(/<script[\s\S]*?<\/script>|<style[\s\S]*?<\/style>/g, " ").replace(/<[^>]+>/g, " ").replace(/\s+/g, " ");
  const pages = (key: string, d: SiteData) => render(site(THEME_TEMPLATES.find((t) => t.key === key)!.theme.pack as string) as never, structuredClone(THEME_TEMPLATES.find((t) => t.key === key)!.pages) as never, d);
  for (const f of pages("clinical_internal", DATA_FAMILY)) assert.doesNotMatch(strip(String(f.body)), /الطبيب المسؤول|مين هيتابع/, f.path);
  const one = { ...DATA_FAMILY, doctors: DATA_FAMILY.doctors.slice(2, 3) } as SiteData;
  assert.match(strip(String(pages("clinical_internal", one).find((f) => f.path === "index.html")!.body)), /الطبيب المسؤول/);
  const bold = strip(String(pages("bold_home", FX.dental).find((f) => f.path === "index.html")!.body));
  assert.doesNotMatch(bold, /<summary>\s*(بيوجع|هحتاج كام جلسة|النتيجة بتدوم)/);
  const docs = String(pages("warm_home", DATA_FAMILY).find((f) => f.path === "doctors/index.html")!.body);
  assert.equal((docs.match(/<h2[^>]*>[^<]*ناس|<h1[^>]*>[\s\S]{0,80}ناس/g) ?? []).length, 1, "one «ناس…» heading");
});
