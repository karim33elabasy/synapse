// Fix round 3 (third design review, CRITIQUE3): every doctor on the doctors page, claims bound explicitly at authoring
// time, landings that sell the right service at its own price (or none), a promise list that never stands alone.
import assert from "node:assert/strict";
import { PAGE_TEMPLATES, render, THEME_TEMPLATES } from "../src/index.ts";
import type { Node } from "../src/index.ts";
import type { SiteData } from "../src/types.ts";
import { DATA_DERMA, DATA_FAMILY, DATA_THIN_DERMA } from "./fixtures/verticals.ts";
import { DATA_GAPS } from "./fixtures/gaps.ts";
import { claimHits, draftClaims } from "../src/claims.ts";
import { libraryLines } from "../src/library/audit.ts";
import { heldLanding, soldService } from "../src/honesty.ts";

const site = (pack: string, settings: Record<string, unknown> = {}, langs: string[] = ["en"]) =>
  ({ subdomain: "hala", default_lang: "ar", extra_langs: langs, theme: { pack }, settings: { show_prices: true, ...settings } });
const textOf = (html: string) => html.replace(/<script[\s\S]*?<\/script>/g, "").replace(/<style[\s\S]*?<\/style>/g, "").replace(/<[^>]+>/g, " ").replace(/&[a-z]+;|&#\d+;/g, " ").replace(/\s+/g, " ");
const mainOf = (html: string) => html.slice(html.indexOf("<main"), html.indexOf("</main>"));
const FX: Record<string, SiteData> = { gaps: DATA_GAPS, derma: DATA_DERMA, family: DATA_FAMILY, thin: DATA_THIN_DERMA } as never;

Deno.test("P0-1: the doctors page shows every doctor exactly once (and About does when it holds the team)", () => {
  const problems: string[] = [];
  for (const t of THEME_TEMPLATES) for (const [fk, data] of Object.entries(FX)) {
    const files = render(site(String(t.theme.pack)) as never, structuredClone(t.pages) as never, data);
    const hasDoctors = files.some((f) => /^doctors\/index\.html$/.test(f.path));
    for (const f of files.filter((x) => x.path.endsWith("index.html"))) {
      const ids = [...mainOf(String(f.body)).matchAll(/data-dr="([^"]+)"/g)].map((m) => m[1]);
      const dup = ids.filter((x, i) => ids.indexOf(x) !== i);
      if (dup.length) problems.push(`${t.key}/${fk} ${f.path}: twice ${[...new Set(dup)].join(",")}`);
      const holds = /^(en\/)?doctors\/index\.html$/.test(f.path) || (!hasDoctors && /^(en\/)?about\/index\.html$/.test(f.path) && ids.length > 0);
      if (holds) {
        const miss = (data.doctors ?? []).filter((d) => !ids.includes(d.id));
        if (miss.length) problems.push(`${t.key}/${fk} ${f.path}: missing ${miss.map((d) => d.id).join(",")}`);
      }
    }
  }
  assert.deepEqual(problems, []);
});

Deno.test("P0-2: every claim-like library line carries an explicit binding (or is on the reviewed allow-list)", () => {
  const out: string[] = [];
  let n = 0;
  for (const l of libraryLines()) {
    n++;
    if (l.bound) continue;
    const h = claimHits(l.text);
    if (h.length) out.push(`${l.where} ${l.path} [${l.lang}] ${h.join(",")}: «${l.text}»`);
  }
  assert.ok(n > 3000, String(n));
  assert.deepEqual([...new Set(out)].slice(0, 40), [], `${out.length} unbound claim lines`);
});

Deno.test("P0-2: the claim patterns catch the usual claims in both languages", () => {
  for (const s of ["أدوات معقّمة لكل مريض", "جهاز ليزر ديود ألماني", "الجلسة مع أخصائية", "النتيجة في جلسة واحدة", "متابعة على واتساب",
    "ملفك محفوظ عندنا", "سعر واضح من غير مفاجآت", "Sterilised instruments", "a female doctor", "results in one session", "We follow up on WhatsApp",
    "Your records on file", "No hidden fees", "100% safe", "the same doctor every visit"]) assert.ok(claimHits(s).length, s);
  for (const s of ["احجز موعدك", "اسأل الدكتور قبل أي خطوة", "اتصل بالاستقبال", "Book a visit", "Ask anything before you start"]) assert.deepEqual(claimHits(s), [], s);
});

Deno.test("P0-2 publish lint: the owner's own claim lines are flagged, bound and library lines are not", () => {
  const draft = { schema: 2, sections: [{ id: "s", type: "section", props: {}, children: [
    { id: "a", type: "text", props: { text: { ar: "أحدث جهاز ليزر في مصر" } } },
    { id: "b", type: "text", props: { text: { ar: "أدوات معقّمة لكل مريض" }, requires: "promise:sterile" } },
    { id: "c", type: "text", props: { text: { ar: "احجز موعدك" } } },
  ] }] };
  const hits = draftClaims(draft);
  assert.equal(hits.length, 1);
  assert.match(hits[0].phrase, /جهاز/);
});

/** A landing rendered for a clinic of `vertical` with `services`. */
function landing(key: string, services: unknown[], vertical: string, extra: Partial<SiteData> = {}) {
  const l = PAGE_TEMPLATES.find((x) => x.key === key)!;
  const home = THEME_TEMPLATES.find((t) => t.theme.pack === l.theme)!;
  const data = { ...DATA_THIN_DERMA, services, ...extra } as unknown as SiteData;
  const pages = structuredClone([home.pages[0], { slug: l.slug, kind: l.kind, title: l.title, draft: l.draft }]);
  const html = String(render(site(l.theme, { vertical }, []) as never, pages as never, data).find((f) => f.path === `${l.slug}/index.html`)!.body);
  return { l, html, first: mainOf(html).match(/<section\b[\s\S]*?<\/section>/)?.[0] ?? "" };
}

Deno.test("P0-3: a landing sells its own kind of service at that service's price — never another vertical's", () => {
  // Bold «تبييض» for a dental clinic with a whitening price and a cheaper check-up: the H1 names whitening, the price is
  // whitening's, the check-up price never shows.
  const sv = [{ id: "w", name: { ar: "تبييض الأسنان" }, price: 2400 }, { id: "c", name: { ar: "كشف أسنان" }, price: 300 }];
  const w = landing("p_bold_whitening", sv, "dental");
  assert.match(textOf(w.first), /تبييض الأسنان/);
  assert.match(textOf(w.first), /2,400/);
  assert.doesNotMatch(textOf(w.first), /\b300\b/);
  assert.equal((w.first.match(/class="amt"/g) ?? []).length, 1, "the price shows once");
  // The same landing on a derma clinic sells nothing: (fix round 4) the page is not published at all.
  const lw = PAGE_TEMPLATES.find((x) => x.key === "p_bold_whitening")!;
  assert.deepEqual(heldLanding({ services: [{ id: "x", name: { ar: "تقشير البشرة" }, price: 900 }, { id: "k", name: { ar: "كشف جلدية" }, price: 350 }] } as never, lw.draft.page), ["whitening"]);
  // A landing whose keywords match no service: no sold service, price-free.
  const l = PAGE_TEMPLATES.find((x) => x.key === "p_bold_whitening")!;
  assert.equal(soldService({ services: [{ id: "c", name: { ar: "كشف أسنان" }, price: 300 }] } as never, l.draft.page), null);
});

Deno.test("P0-3: a bundle landing shows the owner's offer price or a price-free list — never one service's price", () => {
  const sv = [{ id: "c", name: { ar: "كشف أسنان" }, price: 300 }, { id: "t", name: { ar: "تنظيف الأسنان" }, price: 500 }];
  const a = landing("p_clinical_dental_offer", sv, "dental");
  assert.doesNotMatch(a.first, /class="of-big"/);
  assert.doesNotMatch(textOf(a.first), /\b(300|500)\b/);
  assert.match(a.first, /class="of-inc"/, "what the visit includes");
  // The lead form preselects nothing it does not sell.
  assert.doesNotMatch(a.html, /<option[^>]*selected[^>]*>[^<]*تبييض/);
});

Deno.test("P0-3: the lead form on a landing preselects the sold service", () => {
  const sv = [{ id: "w", name: { ar: "تبييض الأسنان" }, price: 2400 }, { id: "c", name: { ar: "كشف أسنان" }, price: 300 }];
  const w = landing("p_bold_whitening", sv, "dental");
  const sel = w.html.match(/<option value="w"[^>]*>/)?.[0] ?? "";
  if (sel) assert.match(sel, /selected/);
});

Deno.test("promise lists: fewer than three live promises → the list and its heading's claim are gone", () => {
  let shown = 0;
  for (const t of THEME_TEMPLATES) {
    const files = render(site(String(t.theme.pack)) as never, structuredClone(t.pages) as never, { ...DATA_THIN_DERMA, proof: { promises: ["sterile", "records"] } } as never);
    for (const f of files.filter((x) => x.path.endsWith("index.html"))) {
      const main = mainOf(String(f.body));
      for (const ul of main.match(/<ul\b[\s\S]*?<\/ul>/g) ?? []) {
        if (!/أدوات معقّمة ومغلّفة لكل مريض|ملفك الطبي محفوظ عندنا/.test(ul)) continue;
        assert.ok((ul.match(/<li\b/g) ?? []).length >= 3, `${t.key} ${f.path}: a promise list of fewer than three lines`);
      }
      assert.doesNotMatch(textOf(main), /حاجات مش بنتنازل عنها|من غير مفاجآت\./, `${t.key} ${f.path}: a promise heading without its list`);
    }
    const full = render(site(String(t.theme.pack)) as never, structuredClone(t.pages) as never,
      { ...DATA_THIN_DERMA, proof: { promises: ["sterile", "records", "written_plan", "receipt", "same_doctor", "followup_whatsapp", "unhurried", "waiting_area", "explained", "agreed_price", "price_before"] } } as never);
    const any = full.some((f) => f.path.endsWith("index.html") && /أدوات معقّمة ومغلّفة لكل مريض/.test(String(f.body)));
    if (any) shown++;
  }
  assert.ok(shown >= 8, `with the promises on, the lists show (${shown} templates)`);
});

void ({} as Node);
