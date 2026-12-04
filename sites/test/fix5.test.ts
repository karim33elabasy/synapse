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
  // A mixed clinic with no physiotherapist but a physio service the owner picked: no spotlight at all.
  const noPhysioDr = { ...DATA_FAMILY, doctors: DATA_FAMILY.doctors.filter((d) => d.id !== "d2") };
  const html2 = String(render(site("warm") as never, structuredClone(pages) as never, noPhysioDr).find((f) => f.path === `${physio.slug}/index.html`)!.body);
  assert.doesNotMatch(html2, /class="dr-spot/);
});
