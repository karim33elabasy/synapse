// Fix round 2 (second design review, CRITIQUE2 fix list): claims bound to the clinic's facts, vertical-aware inner
// pages, landings that sell from data, thin-data adaptation (one doctor → no doctors page, a doctor once per page, no
// dead anchors). Every whole-site template and landing is rendered in published mode.
import assert from "node:assert/strict";
import { heldLanding, PAGE_TEMPLATES, render, THEME_TEMPLATES } from "../src/index.ts";
import type { Node } from "../src/index.ts";
import type { SiteData } from "../src/types.ts";
import { DATA_DERMA, DATA_FAMILY, DATA_THIN_DERMA } from "./fixtures/verticals.ts";
import { DATA_GAPS } from "./fixtures/gaps.ts";
import { claimLint } from "../src/claims.ts";

const site = (pack: string, settings: Record<string, unknown> = {}, langs: string[] = ["en"]) =>
  ({ subdomain: "hala", default_lang: "ar", extra_langs: langs, theme: { pack }, settings: { show_prices: true, ...settings } });
type P = { slug: string; kind: string; title: unknown; draft: { schema: 2; sections: Node[]; page?: Record<string, unknown> } };

/** A clinic with no facts beyond a name, one doctor, a phone and three unpriced services: no WhatsApp, no address,
 * no prices shown, no reviews, rating, insurers, promises, offer or instalments. */
export const DATA_FACTLESS: SiteData = {
  ...DATA_THIN_DERMA,
  whatsapp: null,
  show_prices: false,
  branches: [{ id: "b1", name: { ar: "مدينة نصر" }, address: null, phone: null, hours: [] }],
  services: DATA_THIN_DERMA.services.map((v) => ({ ...v, price: null })),
  proof: {},
} as unknown as SiteData;

function* cases() {
  for (const t of THEME_TEMPLATES) yield { key: t.key, pack: String(t.theme.pack), kind: "template", pages: structuredClone(t.pages) as unknown as P[] };
  for (const l of PAGE_TEMPLATES) {
    const home = THEME_TEMPLATES.find((t) => t.theme.pack === l.theme)!;
    yield { key: l.key, pack: l.theme, kind: "landing", slug: l.slug, pages: structuredClone([home.pages[0], ...home.pages.filter((p) => p.slug === "privacy"), { slug: l.slug, kind: l.kind, title: l.title, draft: l.draft }]) as unknown as P[] };
  }
}
const textOf = (html: string) => html.replace(/<script[\s\S]*?<\/script>/g, "").replace(/<style[\s\S]*?<\/style>/g, "").replace(/<[^>]+>/g, " ").replace(/&[a-z]+;|&#\d+;/g, " ").replace(/\s+/g, " ");
const mainOf = (html: string) => html.slice(html.indexOf("<main"), html.indexOf("</main>"));
/** Every published page (Arabic and English) of a case: [path, html]. */
function published(k: ReturnType<typeof cases> extends Generator<infer X> ? X : never, data: SiteData, langs = ["en"]): [string, string][] {
  const files = render(site(k.pack, {}, langs), structuredClone(k.pages) as never, data);
  return files.filter((f) => f.path.endsWith("index.html") && !f.path.includes("privacy")).map((f) => [f.path, String(f.body)]);
}

Deno.test("claims (P0-2): a facts-empty clinic's published pages carry no unbacked claim (Arabic and English)", () => {
  const problems: string[] = [];
  for (const k of cases()) {
    for (const [path, html] of published(k, DATA_FACTLESS)) {
      for (const hit of claimLint(textOf(mainOf(html)), DATA_FACTLESS)) problems.push(`${k.key} ${path}: ${hit}`);
    }
  }
  assert.deepEqual(problems.slice(0, 40), [], `${problems.length} unbacked claims`);
});

/** Words that belong to another vertical (fix #3). */
const WRONG: Record<string, RegExp> = {
  derma: /أطفال|طفلك|العيلة|العائلة|تطعيم|أسنان|سنان|ابتسام|ضرس|تقويم|children|child's|vaccin|family|teeth|tooth|dental|smile|braces/i,
  family: /أسنان|سنان|ابتسام|ضرس|تقويم|جلد|بشرة|ليزر|تقشير|teeth|tooth|dental|smile|braces|skin|laser|peel/i,
};
Deno.test("vertical (P0-3): every template and landing page reads right for a skin clinic and a family clinic", () => {
  const problems: string[] = [];
  for (const [vx, data] of [["derma", DATA_DERMA], ["derma", DATA_THIN_DERMA], ["family", DATA_FAMILY]] as const) {
    for (const k of cases()) {
      // A template or landing made for one vertical (dental implants, a children's visit) is not offered to another.
      const own = k.kind === "template" ? THEME_TEMPLATES.find((t) => t.key === k.key)?.vertical ?? null
        : /whiten|implant|hollywood|dental/.test(k.key) ? "dental" : /laser|skin/.test(k.key) ? "derma" : /pediatric|kids/.test(k.key) ? "pediatrics" : /physio/.test(k.key) ? "physio" : /internal/.test(k.key) ? "general" : null;
      if (own && (vx === "derma" ? own !== "derma" : ["dental", "derma"].includes(own))) continue;
      for (const [path, html] of published(k, data, [])) {
        // The clinic's own data (its name, services, doctors) may say anything; only the template's words are checked.
        let t = textOf(mainOf(html));
        for (const s of [data.clinic.name, ...data.services.map((x) => x.name), ...data.doctors.flatMap((x) => [x.name, x.specialty, x.title])]) {
          for (const v of Object.values((s ?? {}) as Record<string, string>)) if (v) t = t.split(v).join(" ");
        }
        const m = t.match(WRONG[vx]);
        if (m) problems.push(`${vx} ${k.key} ${path}: «${t.slice(Math.max(0, m.index! - 30), m.index! + 30)}»`);
      }
    }
  }
  assert.deepEqual(problems.slice(0, 40), [], `${problems.length} wrong-vertical lines`);
});

Deno.test("landings (P0-1): a published first screen that talks about the price shows a number", () => {
  const problems: string[] = [];
  for (const data of [DATA_THIN_DERMA, DATA_FACTLESS, DATA_DERMA, DATA_GAPS]) {
    for (const k of cases()) {
      if (k.kind !== "landing") continue;
      const html = published(k, data, []).find(([p]) => p === `${k.slug}/index.html`)?.[1];
      // Fix round 4: a landing for a treatment the clinic does not sell is left out of the published site.
      if (heldLanding(data, (PAGE_TEMPLATES.find((l) => l.key === k.key)?.draft.page))) { assert.ok(!html, k.key + " held"); continue; }
      assert.ok(html, k.key);
      const first = mainOf(html!).match(/<section\b[\s\S]*?<\/section>/)?.[0] ?? "";
      const h1 = textOf(first.match(/<h1[\s\S]*?<\/h1>/)?.[0] ?? "");
      if (/سعر|price/i.test(h1) && !/[0-9٠-٩]/.test(textOf(first))) problems.push(`${k.key}: «${h1.trim()}» without a number`);
    }
  }
  assert.deepEqual(problems, []);
});

Deno.test("landings (P0-1): each landing names the service it sells; with a priced service its hero shows «يبدأ من» and the price", () => {
  const LANDS = PAGE_TEMPLATES.filter((l) => l.kind === "landing");
  for (const l of LANDS) {
    const pg = l.draft.page as Record<string, unknown>;
    assert.ok(typeof pg?.sells_match === "string" && pg.sells_match.length > 2, l.key + ": sells_match");
    new RegExp(pg.sells_match as string, "i");
  }
  // A clinic that prices the service of each landing.
  for (const l of LANDS) {
    const re = new RegExp((l.draft.page as Record<string, string>).sells_match, "i");
    const name = ["كشف أسنان", "زراعة أسنان", "تبييض الأسنان", "تقويم الأسنان", "ابتسامة هوليود فينير", "ليزر إزالة الشعر", "تقشير البشرة", "كشف أطفال", "جلسة تقييم علاج طبيعي", "كشف باطنة", "حشو العصب", "بوتوكس", "فيلر"].find((n) => re.test(n));
    assert.ok(name, l.key + ": the regex matches no usual service name");
    const data = { ...DATA_THIN_DERMA, services: [{ id: "x1", name: { ar: name }, price: 1500 }, ...DATA_THIN_DERMA.services] } as unknown as SiteData;
    const home = THEME_TEMPLATES.find((t) => t.theme.pack === l.theme)!;
    const pages = structuredClone([home.pages[0], { slug: l.slug, kind: l.kind, title: l.title, draft: l.draft }]);
    // Fix round 3 (P0-3): the clinic's vertical fits the landing's (a derma clinic never sells a dental landing).
    const vert = (l.draft.page as Record<string, string>).sells_vertical;
    const html = String(render(site(l.theme, vert ? { vertical: vert } : {}, []), pages as never, data).find((f) => f.path === `${l.slug}/index.html`)!.body);
    const first = mainOf(html).match(/<section\b[\s\S]*?<\/section>/)?.[0] ?? "";
    if ((l.draft.page as Record<string, unknown>).sells_bundle) {
      // A bundle never borrows one service's price: without the owner's offer price it lists what is included.
      assert.doesNotMatch(first, /class="of-big"/, l.key + ": a bundle shows no single service's price");
      continue;
    }
    assert.match(first, /class="of-big"/, l.key + ": the price block in the hero");
    assert.match(textOf(first), /يبدأ من\s*1,500/, l.key);
  }
});

Deno.test("thin data (#4): one doctor → no /doctors/ page, no menu link to it, a doctor once per page, no dead anchors", () => {
  const problems: string[] = [];
  for (const k of cases()) {
    if (k.kind !== "template") continue;
    const files = render(site(k.pack, {}, []), structuredClone(k.pages) as never, DATA_THIN_DERMA);
    if (files.some((f) => /^(doctors|team)\/index\.html$/.test(f.path))) problems.push(`${k.key}: a doctors page`);
    for (const f of files.filter((x) => x.path.endsWith(".html"))) {
      const html = String(f.body);
      if (/href="\/(doctors|team)\/?"/.test(html)) problems.push(`${k.key} ${f.path}: link to the doctors page`);
      const n = (mainOf(html).match(/د\. هالة سمير/g) ?? []).length;
      const cards = (mainOf(html).match(/class="[^"]*\bdr-(?:card|row|spot|line)\b/g) ?? []).length;
      if (cards > 1) problems.push(`${k.key} ${f.path}: ${cards} doctor cards for one doctor (${n} names)`);
      const ids = new Set([...html.matchAll(/\sid="([^"]+)"/g)].map((m) => m[1]));
      for (const m of html.matchAll(/href="#([a-z][\w-]*)"/g)) if (!ids.has(m[1])) problems.push(`${k.key} ${f.path}: dead #${m[1]}`);
    }
  }
  assert.deepEqual(problems.slice(0, 40), [], `${problems.length} problems`);
});

Deno.test("server-side check (fix round 2): what the editor saves — the sold service, its keywords, an example offer — passes validateSite (editor save and the Worker's publish check)", async () => {
  const { validateSite } = await import("../src/index.ts");
  const svc = DATA_GAPS.services[0].id;
  for (const k of cases()) {
    if (k.kind !== "landing") continue;
    const pages = structuredClone(k.pages);
    const pg = pages[pages.length - 1];
    pg.draft.page = { ...(pg.draft.page ?? {}), sells_service: svc, sells_match: "زراعة|implant" };
    const offers = JSON.stringify(pg.draft).includes('"type":"offer"');
    const v = validateSite(site(k.pack), pages);
    assert.ok(v.ok, `${k.key}: ${JSON.stringify(!v.ok && v.errors.slice(0, 3))}`);
    if (offers) assert.ok(JSON.stringify(pg.draft).includes('"offer_example":true') || JSON.stringify(pg.draft).includes('"sells":true'), `${k.key} offer`);
    render(site(k.pack), pages as never, DATA_GAPS);
  }
  const bad = structuredClone([...cases()].find((x) => x.kind === "landing")!.pages);
  bad[bad.length - 1].draft.page = { sells_service: 42 };
  assert.equal(validateSite(site("clinical"), bad).ok, false, "a sold service that is not an id is refused");
});
