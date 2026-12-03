// Spec 026 design gaps in the renderer: doctors' website profiles and the clinic's proof data reach the widgets through
// the data sanitiser; portraits keep their focal point; empty proof shows nothing; old gradients render as theme
// surfaces; the booking config carries the numerals; live «أقرب ميعاد»; plus the core primitives the library asked
// for (steps, filled WhatsApp button, {doctor}, testimonials «single», counts of one hidden, no empty menu).
import assert from "node:assert/strict";
import { render, validateSite } from "../src/index.ts";
import type { Node } from "../src/index.ts";
import { DATA } from "./fixtures/elmagd.ts";
import { DATA_PORTRAITS as DATA_GAPS, PORTRAITS } from "./fixtures/gaps.ts";

const SITE = (pack: string) => ({ subdomain: "elmagd", default_lang: "ar", extra_langs: ["en"], theme: { pack }, settings: { show_prices: true } });
const PRIVACY = { slug: "privacy", kind: "page", title: {}, draft: { schema: 2, sections: [] } };
const one = (...items: Node[]): Node => ({ id: "s1", type: "section", children: [{ id: "r1", type: "row", props: { layout: "1" }, children: [{ id: "c1", type: "column", children: items }] }] });
const home = (pack: string, items: Node[], data: unknown = DATA_GAPS, section: Partial<Node> = {}) => {
  const pages = [{ slug: "", kind: "home", title: {}, draft: { schema: 2, sections: [{ ...one(...items), ...section }] } }, PRIVACY];
  const v = validateSite(SITE(pack), pages as never);
  assert.ok(v.ok, JSON.stringify(!v.ok && v.errors.slice(0, 3)));
  const files = render(SITE(pack), pages as never, data as never);
  return { html: files.find((f) => f.path === "index.html")!.body, files };
};

Deno.test("doctor profiles: the starter portrait at its focal point, title, credentials; plate without a photo", () => {
  for (const variant of ["grid", "row", "spotlight", "carousel"]) {
    const { html } = home("clinical", [{ id: "w1", type: "doctors", props: { variant } }]);
    assert.ok(html.includes(PORTRAITS.d1.url.split("?")[0]), variant);
    assert.match(html, /class="[^"]*fx-5 fy-3/, variant);
  }
  const { html } = home("clinical", [{ id: "w1", type: "doctors", props: { variant: "spotlight" } }]);
  assert.ok(html.includes("دكتوراه جراحة الفم") && html.includes("بيتكلم: العربية · English"));
  // The photographer is credited at the foot of the page.
  assert.ok(html.includes("Muhammad Hicham"));
  // No portrait at all: the text doctor card (fix round P1-1), never a stranger's photo nor a row of letter plates in
  // the portrait slot. Fix round 4 (CRITIQUE4 P1-9): the only plate is the small monogram at the card's head.
  for (const variant of ["grid", "row", "carousel", "spotlight"]) {
    const bare = home("clinical", [{ id: "w1", type: "doctors", props: { variant } }], DATA).html;
    const plates = bare.match(/class="plate[^"]*"/g) ?? [];
    assert.ok(!bare.includes("images.unsplash.com/photo-1645066928295") && plates.every((x) => x === 'class="plate pl-mono sm"'), variant);
    assert.ok(!/class="ph"><span class="plate/.test(bare), variant);
    assert.ok(bare.includes(variant === "spotlight" ? "dr-spot no-ph" : 'class="dr-text'), variant);
  }
});

Deno.test("proof: rating with its source, years, cases from the owner's data; nothing invented when empty", () => {
  const stats = { id: "w1", type: "stats", props: { items: [{ kind: "rating" }, { kind: "years" }, { kind: "cases" }] } } as Node;
  const { html } = home("atelier", [stats]);
  assert.ok(html.includes("312") && html.includes("Google") && html.includes("ابتسامة رجعت"));
  const empty = home("atelier", [stats], DATA).html;
  assert.ok(!empty.includes("Google") && !empty.includes("w-stats"), "no proof → the widget hides");
});

Deno.test("data sanitiser: bad profile parts are dropped, proof kept only as an object", () => {
  const bad = structuredClone(DATA_GAPS) as unknown as { doctors: Record<string, unknown>[]; proof: unknown };
  bad.doctors[0].stock = { ...PORTRAITS.d1, url: "https://evil.example/x.jpg" };
  bad.doctors[0].fx = 900;
  bad.proof = ["x"];
  const { html } = home("clinical", [{ id: "w1", type: "doctors", props: { variant: "grid" } }], bad);
  assert.ok(!html.includes("evil.example"));
});

Deno.test("steps, filled WhatsApp, {doctor}, testimonials single, counts of one", () => {
  const { html, files } = home("warm", [
    { id: "h1", type: "heading", props: { text: { ar: "احجز مع {doctor}", en: "Book with {doctor}" }, level: "h2" } },
    { id: "st", type: "steps", props: { layout: "horizontal", items: [{ title: { ar: "الكشف" }, text: { ar: "بنفحص" }, time: { ar: "٢٠ دقيقة" } }, { title: { ar: "الخطة" } }] } },
    { id: "b1", type: "button", props: { label: { ar: "واتساب" }, link: "@whatsapp", variant: "whatsapp_fill" } },
    { id: "t1", type: "testimonials", props: { variant: "single", items: [{ text: { ar: "شرحوا كل حاجة قبل ما يبدأوا." }, name: "منى", treatment: { ar: "تقويم" }, consented: true }] } },
  ]);
  assert.ok(html.includes("احجز مع د. أحمد المجد"));
  assert.match(html, /<ol class="[^"]*e-steps hz/);
  assert.ok(html.includes("٢٠ دقيقة") && html.includes(">01<"));
  assert.match(html, /class="btn btn-wa btn-waf/);
  assert.ok(html.includes('class="ts-1"') && html.includes('<span class="tr">تقويم</span>'));
  assert.ok(files.find((f) => f.path === "assets/site.css")!.body.includes(".btn-wa.btn-waf.btn-waf"));
  const thin = { ...structuredClone(DATA), doctors: DATA.doctors.slice(0, 1) };
  const one1 = home("bold", [{ id: "w1", type: "stats", props: { items: [{ kind: "doctors" }, { kind: "services" }] } }], thin).html;
  assert.ok(!/<b[^>]*><span>1<\/span>/.test(one1) && !/>١</.test(one1), "a count of one is not shown");
});

Deno.test("responsive core: tablet tier, container-driven stats and offers, 44 px touch targets", () => {
  const css = home("clinical", []).files.find((f) => f.path === "assets/site.css")!.body;
  for (const s of ["@media (max-width:1023.98px)", ".w-stats{container-type:inline-size}", "@container (max-width:36rem)", ".w-offer{container-type:inline-size}",
    ".nav a{display:inline-flex;align-items:center;justify-content:center;min-height:44px;min-width:44px}", ".hours summary{display:flex;align-items:center;min-height:44px}", ".dr-grid.dn-1"]) assert.ok(css.includes(s), s);
  // 44 px targets at every width, not only on touch (the owner checks desktop too).
  assert.ok(!css.includes("@media (pointer:coarse),(max-width:1023.98px){.ft ul"));
});
