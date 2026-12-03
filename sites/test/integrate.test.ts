// Spec 026 integration of the theme libraries: example values (flag, listing, cleared on edit), the payments row,
// the offer pill, the calm before / after frame plate (editor only), five-digit price plates, minimal chrome without a
// menu button, and the library's whole-site templates / landings carrying their example flags.
import assert from "node:assert/strict";
import { examplesIn, PAGE_TEMPLATES, plateHtml, render, settleExamples, THEME_TEMPLATES, validateSite } from "../src/index.ts";
import { editorCanvas, previewPage } from "../src/render.ts";
import type { Node } from "../src/index.ts";
import { DATA } from "./fixtures/elmagd.ts";

const SITE = (pack: string) => ({ subdomain: "elmagd", default_lang: "ar", extra_langs: ["en"], theme: { pack }, settings: { show_prices: true } });
const PRIVACY = { slug: "privacy", kind: "page", title: {}, draft: { schema: 2, sections: [] } };
const one = (...items: Node[]): Node => ({ id: "s1", type: "section", children: [{ id: "r1", type: "row", props: { layout: "1" }, children: [{ id: "c1", type: "column", children: items }] }] });
const page = (pack: string, items: Node[], extra: Record<string, unknown> = {}) => {
  const pages = [{ slug: "", kind: "home", title: {}, draft: { schema: 2, sections: [one(...items)] } }, PRIVACY, ...(extra.pages as unknown[] ?? [])];
  const v = validateSite(SITE(pack), pages as never);
  assert.ok(v.ok, JSON.stringify(!v.ok && v.errors.slice(0, 3)));
  return pages;
};
const html = (pack: string, items: Node[]) => render(SITE(pack), page(pack, items) as never, DATA).find((f) => f.path === "index.html")!.body;

Deno.test("example values: listed per kind, cleared when the owner edits the value, kept when only consent changes", () => {
  const offer = { id: "o1", type: "offer", props: { title: { ar: "تبييض" }, price: 2400, example: true } } as Node;
  const quotes = { id: "t1", type: "testimonials", props: { items: [{ text: { ar: "ممتاز" }, example: true }, { text: { ar: "رأي حقيقي" } }] } } as Node;
  const payers = { id: "i1", type: "insurance", props: { variant: "payments", items: [{ name: { ar: "valU" }, example: true }] } } as Node;
  page("clinical", [offer, quotes, payers]);
  const ex = examplesIn([one(offer, quotes, payers)]);
  assert.deepEqual(ex.map((x) => x.kind), ["price", "quote", "payer"]);
  assert.equal(ex[0].label, "تبييض — 2,400");
  // Editing the price makes it the owner's; ticking consent on a quote does not.
  const p0 = offer.props as Record<string, unknown>;
  assert.equal(settleExamples("offer", p0, { ...p0, price: 2600 }, { price: 2600 }).example, undefined);
  assert.equal(settleExamples("offer", p0, { ...p0, sticker: { ar: "-10%" } }, { sticker: { ar: "-10%" } }).example, undefined);
  assert.equal(settleExamples("offer", p0, { ...p0, countdown: true }, { countdown: true }).example, true);
  const q0 = quotes.props as { items: Record<string, unknown>[] };
  const consent = { items: [{ ...q0.items[0], consented: true }, q0.items[1]] };
  assert.equal((settleExamples("testimonials", q0, consent, consent).items as Record<string, unknown>[])[0].example, true);
  const typed = { items: [{ ...q0.items[0], text: { ar: "كلام المريض" } }, q0.items[1]] };
  assert.equal((settleExamples("testimonials", q0, typed, typed).items as Record<string, unknown>[])[0].example, undefined);
  // Fix round (honesty layer): the published page leaves example values out; the editor preview badges them.
  assert.ok(!html("clinical", [offer]).includes("2,400"));
  const pv = previewPage(SITE("clinical"), page("clinical", [offer]) as never, DATA, "", "ar");
  assert.ok(pv.html.includes("2,400") && pv.html.includes('data-ex="مثال"'));
});

Deno.test("library: every typed price, quote and payer of the templates and landings is an example", () => {
  // Fix round 2: a landing hero's offer keeps its numbers as `offer_example` (stripped on publish, the clinic's price
  // shows instead); every other typed price makes the offer an example.
  const offers = (v: unknown, out: Record<string, unknown>[] = []): Record<string, unknown>[] => {
    if (Array.isArray(v)) v.forEach((x) => offers(x, out));
    else if (v && typeof v === "object") {
      const o = v as Record<string, unknown>;
      if (o.type === "offer" && o.props) out.push(o.props as Record<string, unknown>);
      Object.values(o).forEach((x) => offers(x, out));
    }
    return out;
  };
  for (const t of THEME_TEMPLATES) for (const pg of t.pages) {
    for (const p of offers(pg.draft)) if (typeof p.price === "number") assert.ok(p.example === true || p.offer_example === true, t.key);
  }
  const bold = PAGE_TEMPLATES.find((x) => x.key === "p_bold_whitening")!;
  const kinds = new Set(examplesIn(bold.draft.sections).map((x) => x.kind));
  // Fix round: payment chips now come from the clinic's own list (proof.payments), so the template has no payer samples.
  assert.ok(kinds.has("price") && kinds.has("quote"), [...kinds].join());
});

Deno.test("payments row: text chips only (no logos), its own label, never the clinic's insurers", () => {
  const h = html("bold", [{ id: "i1", type: "insurance", props: { variant: "payments", items: [{ name: { ar: "valU" } }, { name: { ar: "كاش" } }] } } as Node]);
  assert.match(h, /<div class="pay"><span class="lbl">.*طرق الدفع<\/span><ul><li>valU<\/li><li>كاش<\/li><\/ul><\/div>/);
  const none = html("bold", [{ id: "i1", type: "insurance", props: { variant: "payments", items: [] } } as Node]);
  assert.ok(!none.includes('class="pay"'));
});

Deno.test("offer pill, five-digit price plate, before / after frame in the editor only, no menu button without links", () => {
  // The pill needs an owner offer with an end date on the site (fix round honesty layer); without one, the plain eyebrow.
  const owned = { id: "o9", type: "offer", props: { title: { ar: "فينير" }, until: "2027-01-31" } } as Node;
  assert.match(html("noir", [{ id: "e1", type: "eyebrow", props: { tag: { ar: "عرض الشهر" }, text: { ar: "فينير" } } } as Node, owned]), /class="[^"]*eb tagged[^"]*"><span class="tag">عرض الشهر<\/span><span>فينير<\/span>/);
  assert.ok(!html("noir", [{ id: "e1", type: "eyebrow", props: { tag: { ar: "عرض الشهر" }, text: { ar: "فينير" } } } as Node]).includes("عرض الشهر"));
  assert.ok(plateHtml("stripe", "x", "16000").includes('class="ltr-big n5">16000<'));
  assert.ok(plateHtml("frame", "x").includes("pl-frame"));
  const ba = { id: "b1", type: "before_after", props: { variant: "pairs", pairs: [] } } as Node;
  assert.ok(!html("clinical", [ba]).includes("ba-empty"), "nothing on the published page");
  const canvas = editorCanvas(SITE("clinical") as never, page("clinical", [ba]) as never, DATA, "", "ar");
  assert.ok(JSON.stringify(canvas).includes("ba-empty") && JSON.stringify(canvas).includes("pl-frame"), "a calm frame pair in the editor");
  // A minimal-chrome landing: no hamburger, the language switch stays in the bar.
  const pages = page("clinical", [], { pages: [{ slug: "offer", kind: "landing", title: { ar: "عرض" }, draft: { schema: 2, sections: [one({ id: "h1", type: "heading", props: { text: { ar: "عرض" }, level: "h1" } } as Node)], page: { chrome: "minimal" } } }] });
  const landing = render(SITE("clinical"), pages as never, DATA).find((f) => f.path === "offer/index.html")!.body;
  assert.ok(!landing.includes('<details class="menu"') && landing.includes('class="top no-menu"') && landing.includes('class="langs"'));
});
