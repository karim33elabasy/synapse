// T018: renderer safety and behaviour. Run: `deno test sites/test`.

import assert from "node:assert/strict";
import { render, validateSite, PAGE_BUDGET_BYTES, TEMPLATES, TEMPLATES_V1, CSP, safeUrl, escHtml, LIBRARY } from "../src/index.ts";
import type { Field } from "../src/schema.ts";
import type { OutputFile, Page, Section } from "../src/index.ts";
import { DATA, PAGE_CODES, siteFor } from "./fixtures/elmagd.ts";
import { BEGIN_LANGUAGES, BEGIN_LANGUAGES_EN, BEGIN_SITE, BEGIN_SITE_EN, beginPages, REAL_DATA } from "./fixtures/elmagd_real.ts";
import { errorDetail, normaliseData } from "../src/index.ts";

const file = (files: OutputFile[], path: string) => {
  const f = files.find((x) => x.path === path);
  assert.ok(f, `missing ${path}`);
  return f!.body;
};

const XSS = [
  `<script>alert(1)</script>`,
  `"><img src=x onerror=alert(1)>`,
  `' onmouseover='alert(1)`,
  `javascript:alert(1)`,
  `</style><script>alert(1)</script>`,
  `{{constructor.constructor('alert(1)')()}}`,
  "‮gnp.exe",
];

/** Puts a payload (cut to each field's limit) into every text field of every section of every page. */
function poison(pages: Page[], payload: string): Page[] {
  const fill = (v: unknown, f: Field | undefined): unknown => {
    if (!f) return v;
    if (f.k === "text") {
      const s = [...payload].slice(0, f.max).join("");
      return { ar: s, en: s };
    }
    if (f.k === "list" && Array.isArray(v)) {
      return v.map((it) => Object.fromEntries(Object.entries(it as object).map(([k, x]) => [k, fill(x, f.of[k])])));
    }
    return v;
  };
  return pages.map((p) => ({
    ...p,
    title: { ar: payload, en: payload },
    draft: {
      v: 1,
      sections: p.draft.sections.map((s) => ({
        ...s,
        content: Object.fromEntries(
          Object.keys(LIBRARY[s.type].fields).map((k) => [k, fill(s.content[k], LIBRARY[s.type].fields[k])])
            .filter(([, v]) => v !== undefined),
        ),
      })),
    },
  }));
}

Deno.test("schema: the three templates are valid", () => {
  for (const key of Object.keys(TEMPLATES_V1)) {
    const { site, pages } = siteFor(key);
    const r = validateSite(site, pages);
    assert.deepEqual(r.errors, [], key);
  }
});

Deno.test("schema: refuses unknown types, fields, languages, long text, bad ids and settings", () => {
  const { site, pages } = siteFor("general");
  const bad = structuredClone(pages);
  const s = bad[0].draft.sections;
  s.push({ id: "x1", type: "html", version: 1, content: { code: { ar: "<b>" } } });
  s.push({ id: "x2", type: "text", version: 1, content: { title: { ar: "a".repeat(81) }, style: "red" } });
  s.push({ id: "x3", type: "text", version: 1, content: { title: { "fr<": "bonjour" } } });
  s.push({ id: "X 4", type: "text", version: 2, content: {} });
  s.push({ id: "x5", type: "text", version: 1, content: {}, settings: { mobile: { css: "color:red" }, watch: {} } as never });
  s.push({ id: "x5", type: "services", version: 1, content: { items: ["v1", "v1", "<x>"] } });
  const codes = validateSite(site, bad).errors.map((e) => e.code).sort();
  for (const c of ["unknown_type", "unknown_field", "too_long", "unknown_language", "bad_id", "unknown_version", "duplicate_id"]) {
    assert.ok(codes.includes(c), `expected ${c} in ${codes.join(",")}`);
  }
  assert.equal(validateSite(site, Array(31).fill(0).map((_, i) => ({ ...pages[1], slug: "p" + i }))).ok, false);
  const many = structuredClone(pages);
  many[0].draft.sections = Array.from({ length: 31 }, (_, i) => ({ id: "t" + i, type: "text", version: 1, content: {} }));
  assert.ok(validateSite(site, many).errors.some((e) => e.code === "too_many"));
  assert.equal(validateSite({ ...site, subdomain: "-bad-" }, pages).ok, false);
  assert.equal(validateSite({ ...site, extra_langs: ["en", "en"] }, pages).ok, false);
  assert.equal(validateSite({ ...site, theme: { palette: "url(javascript:1)" } }, pages).ok, false);
  assert.equal(validateSite(site, [{ ...pages[0] }, { ...pages[1], slug: "en" }]).ok, false, "slug equal to a language");
  assert.equal(validateSite(site, [pages[1]]).ok, false, "no home page");
});

Deno.test("escaping: script in every text field comes out as text", () => {
  for (const key of Object.keys(TEMPLATES_V1)) {
    const { site, pages } = siteFor(key);
    for (const payload of XSS) {
      const data = structuredClone(DATA);
      data.clinic.name = { ar: payload, en: payload };
      data.doctors[0].name = { ar: payload };
      data.services[0].name = { ar: payload, en: payload };
      data.branches[0].address = { ar: payload };
      data.branches[0].map_url = "javascript:alert(1)";
      data.clinic.logo_url = "javascript:alert(1)";
      // Control and bidi override characters are refused in page text; in clinic data they are dropped.
      const hasControl = /[\u202A-\u202E]/.test(payload);
      if (hasControl) assert.throws(() => render(site, poison(pages, payload), data), /invalid_site/);
      const files = render(site, hasControl ? pages : poison(pages, payload), data, { pageCodes: PAGE_CODES });
      for (const f of files.filter((x) => x.type.startsWith("text/html"))) {
        const b = f.body;
        assert.ok(!b.includes("<script>alert"), `${key} ${f.path}: raw script`);
        assert.ok(!/<img[^>]*onerror/i.test(b), `${key} ${f.path}: attribute injection`);
        // Attribute values are quoted and escaped: drop them, then no tag may carry an on* attribute.
        assert.ok(!/<[a-z][^>]*\son\w+\s*=/i.test(b.replace(/"[^"]*"/g, '""')), `${key} ${f.path}: event handler attribute`);
        assert.ok(!/href="\s*javascript:/i.test(b) && !/src="\s*javascript:/i.test(b), `${key} ${f.path}: javascript url`);
        assert.ok(!b.includes("‮"), `${key} ${f.path}: bidi override kept`);
        // The only scripts are our own file and nothing inline.
        const scripts = b.match(/<script\b[^>]*>/g) ?? [];
        for (const sc of scripts) assert.match(sc, /^<script (src="(\.\.\/)*assets\/(form|booking|ui)\.js" defer|type="application\/ld\+json")>$/);
        assert.ok(!/<style\b/.test(b) && !/\sstyle="/.test(b), `${key} ${f.path}: inline style`);
      }
      if (payload.startsWith("<script")) {
        assert.ok(file(files, "index.html").includes("&lt;script&gt;alert(1)&lt;/script&gt;"));
      }
    }
  }
});

Deno.test("escaping: refused link schemes", () => {
  for (const bad of ["javascript:alert(1)", "JaVaScRiPt:alert(1)", "data:text/html,<b>", "vbscript:x", "http://example.com",
    "https://user:pw@evil.com", "https://evil.com/<x>", "https://a.com/ x", "//evil.com", "tel:<script>", "mailto:a@b.c?<x>"]) {
    assert.equal(safeUrl(bad), null, bad);
  }
  assert.equal(safeUrl("https://wa.me/201001234567?text=hi%20there"), "https://wa.me/201001234567?text=hi%20there");
  assert.equal(safeUrl("tel:+20-100-123"), "tel:+20100123");
  assert.equal(safeUrl("mailto:info@clinic.com"), "mailto:info@clinic.com");
  assert.equal(escHtml(`<a href="x">'&`), "&lt;a href=&quot;x&quot;&gt;&#39;&amp;");
  assert.ok(CSP.includes("default-src 'none'") && CSP.includes("frame-ancestors 'none'"));
});

Deno.test("languages: / is Arabic RTL, /en/ is English LTR, with switcher, hreflang and fallback", () => {
  const { site, pages } = siteFor("dental");
  const files = render(site, pages, DATA, { pageCodes: PAGE_CODES });
  const ar = file(files, "index.html");
  const en = file(files, "en/index.html");
  file(files, "privacy/index.html");
  file(files, "en/privacy/index.html");
  assert.match(ar, /<html lang="ar" dir="rtl">/);
  assert.match(en, /<html lang="en" dir="ltr">/);
  for (const b of [ar, en]) {
    assert.ok(b.includes('hreflang="ar" href="https://elmagd.bondxtech.com/"'));
    assert.ok(b.includes('hreflang="en" href="https://elmagd.bondxtech.com/en/"'));
    assert.ok(b.includes('hreflang="x-default" href="https://elmagd.bondxtech.com/"'));
  }
  assert.ok(ar.includes('class="langs"') && ar.includes('href="en/" hreflang="en"'), "switcher on /");
  assert.ok(en.includes('href="../" hreflang="ar"'), "switcher on /en/");
  // A service with no English name shows its Arabic name, marked as Arabic.
  assert.ok(en.includes('<span lang="ar" dir="rtl">خلع ضرس العقل</span>'));
  assert.ok(en.includes("Root canal treatment"));
  // Section text missing in English falls back to Arabic.
  const p2 = structuredClone(pages);
  (p2[0].draft.sections[0].content.title as Record<string, string>) = { ar: "عنوان عربي فقط" };
  const en2 = file(render(site, p2, DATA), "en/index.html");
  assert.ok(en2.includes('<span lang="ar" dir="rtl">عنوان عربي فقط</span>'));
  // Only the default language: no /en/ tree, no switcher.
  const solo = render({ ...site, extra_langs: [] }, pages, DATA);
  assert.ok(!solo.some((f) => f.path.startsWith("en/")));
  assert.ok(!file(solo, "index.html").includes('class="langs"'));
});

Deno.test("empty clinic data: blocks are left out and nothing blocks the render", () => {
  const { site, pages } = siteFor("general");
  const files = render(site, pages, DATA);
  const ar = file(files, "index.html");
  // Branch 2 has no address and no phone: its card has hours only.
  const b2 = ar.slice(ar.indexOf("<h3>فرع التجمع الخامس"));
  const card = b2.slice(0, b2.indexOf("</article>"));
  assert.ok(!card.includes('class="line"'), "no address / phone lines for branch 2");
  assert.ok(card.includes('class="hours"'));
  assert.ok(!ar.includes("<img"), "no logo image");

  const empty = structuredClone(DATA);
  empty.phone = null;
  empty.whatsapp = null;
  empty.branches = [{ id: "b9", name: { ar: "الفرع" }, address: null, phone: null, hours: [] }];
  empty.doctors = [];
  empty.services = [];
  const site2 = { ...site, settings: { show_prices: false } };
  for (const key of Object.keys(TEMPLATES_V1)) {
    const t = siteFor(key);
    const out = file(render({ ...t.site, settings: {} }, t.pages, empty), "index.html");
    for (const type of ["services", "doctors", "hours", "contact", "whatsapp"]) {
      assert.ok(!out.includes(`s-${type}`), `${key}: empty ${type} block left out`);
    }
    assert.ok(!out.includes("tel:") && !out.includes("wa.me"), `${key}: no phone or WhatsApp links`);
    assert.ok(!out.includes('class="hero-card"') || !out.includes("<b>0</b>"));
    assert.ok(out.includes(`id="hero"`) && out.includes("s-booking") && out.includes('class="rq"'), `${key}: hero and form still there`);
  }
  // Prices are shown only when allowed.
  assert.ok(ar.includes("18,000 ج.م"));
  const noPrices = file(render(site2, pages, DATA), "index.html");
  assert.ok(!noPrices.includes('class="price"'));
});

Deno.test("form and WhatsApp: own script, data attribute config, honeypot, consent, page code", () => {
  const { site, pages } = siteFor("dental");
  const files = render(site, pages, DATA, { pageCodes: PAGE_CODES, minSeconds: 3 });
  const ar = file(files, "index.html");
  assert.ok(file(files, "assets/form.js").length > 500);
  assert.match(ar, /<form class="rq" data-syn-form data-config="\{&quot;page&quot;:&quot;&quot;,&quot;consent&quot;:&quot;consent.v1&quot;/);
  assert.ok(ar.includes('name="website"') && ar.includes('tabindex="-1"'));
  assert.ok(ar.includes('href="privacy/"'), "consent line links the privacy page");
  assert.ok(ar.includes("https://wa.me/201001234567?text=") && ar.includes(encodeURIComponent("SP-7K3QMX")));
  // Preview disables the form and asks robots to stay away.
  const pv = render(site, pages, DATA, { preview: true });
  assert.ok(file(pv, "index.html").includes("&quot;preview&quot;:true"));
  assert.ok(file(pv, "index.html").includes('name="robots" content="noindex, nofollow"'));
  assert.match(file(pv, "robots.txt"), /Disallow: \//);
});

Deno.test("same input gives the same bytes; size budget per page", () => {
  for (const key of Object.keys(TEMPLATES_V1)) {
    const { site, pages } = siteFor(key);
    const a = render(site, pages, DATA, { pageCodes: PAGE_CODES });
    const b = render(structuredClone(site), structuredClone(pages), structuredClone(DATA), { pageCodes: { ...PAGE_CODES } });
    assert.deepEqual(a, b, key);
    const css = file(a, "assets/site.css").length;
    const js = a.find((f) => f.path === "assets/form.js")?.body.length ?? 0;
    for (const f of a.filter((x) => x.path.endsWith("index.html"))) {
      const total = new TextEncoder().encode(f.body).length + css + js;
      assert.ok(total < PAGE_BUDGET_BYTES, `${key} ${f.path}: ${total} bytes`);
    }
  }
});

Deno.test("render refuses an invalid site", () => {
  const { site, pages } = siteFor("general");
  assert.throws(() => render({ ...site, default_lang: "xx" }, pages, DATA), /invalid_site/);
});

// Regression (2026-12-01): the real Elmagd draft, exactly as `site_publish_begin` hands it to the Worker
// (row columns on site and pages, only the site's languages, Arabic-only template texts in ar + en,
// no phone, a branch without hours), was refused with 36 errors (`unknown_field`, `unknown_language`).
Deno.test("real Elmagd snapshot from site_publish_begin renders in every template (ar, ar+en)", () => {
  for (const key of Object.keys(TEMPLATES_V1)) {
    for (const [site, langs] of [[BEGIN_SITE, BEGIN_LANGUAGES], [BEGIN_SITE_EN, BEGIN_LANGUAGES_EN]] as const) {
      const pages = beginPages(key) as unknown as Page[];
      const r = validateSite(site, pages, langs);
      assert.deepEqual(r.errors, [], `${key} ${site.extra_langs.join(",")}`);
      const files = render(site as never, pages, REAL_DATA, { languages: langs, pageCodes: { "": "SP-ARXPMT" } });
      const ar = file(files, "index.html");
      assert.ok(ar.includes("Elmagd") && ar.includes("s-booking") && ar.includes("data-syn-form"), key);
      assert.ok(!ar.includes("tel:") && !ar.includes("wa.me"), `${key}: no phone, no WhatsApp`);
      if (key !== "landing_offer") assert.ok(ar.includes("تاج زيركون") && ar.includes("ياسمين عبدالعزيز"), key);
      assert.ok(!ar.includes('class="price"'));
      if (site.extra_langs.length) assert.ok(file(files, "en/index.html").includes('lang="en"'));
      else assert.ok(!files.some((f) => f.path.startsWith("en/")));
    }
  }
});

Deno.test("messy clinic data is cleaned, never refused", () => {
  const messy = {
    clinic: { name: null, brand: { primary: "red;}", accent: 5 } },
    phone: "call me",
    whatsapp: "01000",
    currency: "egp",
    branches: [
      { id: "b1", name: { ar: "  " }, hours: [] },
      { id: "b2", name: "فرع", address: { ar: "x".repeat(1000) }, phone: "+20 (2) 555", hours: [
        { day: 9, open: "9", close: "x" }, { day: 1, open: "09:00:00", close: "17:00:00" }, null,
      ] },
      { id: null, name: { ar: "بلا رقم" } },
    ],
    doctors: [
      { id: "d1", name: { ar: "" } },
      { id: "d2", name: { ar: "د. " + "م".repeat(500), en: 7 }, title: { ar: "\u202Eأخصائي\n" }, specialty: null },
      { id: "d2", name: { ar: "مكرر" } },
      "x",
    ],
    services: Array.from({ length: 300 }, (_, i) => ({ id: "v" + i, name: { ar: "خدمة " + i }, price: [0, null, -5, "250", NaN, 1e12][i % 6] })),
  } as unknown as typeof DATA;
  const n = normaliseData(messy);
  assert.deepEqual(n.clinic.name, {});
  assert.equal(n.branches.length, 1);
  assert.deepEqual(n.branches[0].hours, [{ day: 1, open: "09:00", close: "17:00" }]);
  assert.equal(n.doctors.length, 1);
  assert.equal([...n.doctors[0].name.ar].length, 160);
  assert.ok(!/[\u202E\n]/.test(n.doctors[0].title!.ar));
  assert.equal(n.services.length, 200);
  assert.deepEqual(n.services.slice(0, 6).map((x) => x.price), [null, null, null, 250, null, null]);
  assert.equal(n.currency, null);
  for (const key of Object.keys(TEMPLATES_V1)) {
    for (const extra of [[], ["en"]]) {
      const { site, pages } = siteFor(key, extra);
      const files = render({ ...site, settings: { show_prices: true, phone: "bad", whatsapp: "+1" } }, pages, messy);
      const ar = file(files, "index.html");
      assert.ok(ar.includes("elmagd"), `${key}: subdomain stands in for a missing clinic name`);
      assert.ok(!ar.includes("\u202E") && !ar.includes("wa.me"), key);
      const prices = [...ar.matchAll(/class="price">(?:<small>[^<]*<\/small> )?<b dir="ltr">([^<]*)</g)].map((m) => m[1]);
      if (key !== "landing_offer") assert.deepEqual([...new Set(prices)], ["250"], `${key}: only usable prices`);
    }
  }
});

Deno.test("owner content errors stay errors, with a short detail", () => {
  const { site, pages } = siteFor("general", []);
  const bad = structuredClone(pages);
  (bad[0].draft.sections[2].content.title as Record<string, string>).ar = "a".repeat(81);
  const r = validateSite(site, bad);
  assert.deepEqual(r.errors, [{ path: "pages[0].draft.sections[2].content.title.ar", code: "too_long" }]);
  assert.equal(errorDetail(r.errors), "pages[0].draft.sections[2].content.title.ar too_long");
  assert.equal(errorDetail([...r.errors, ...r.errors, ...r.errors, ...r.errors]).endsWith("(+1 more)"), true);
  // Too long English on an Arabic-only site is not rendered, so not refused; on an ar+en site it is.
  const en = structuredClone(pages);
  (en[0].draft.sections[2].content.title as Record<string, string>).en = "a".repeat(81);
  assert.ok(validateSite(site, en).ok);
  assert.equal(validateSite({ ...site, extra_langs: ["en"] }, en).ok, false);
});

// ------------------------------------------------------------------------------------------------ phase 2 (US5)
import { previewSections, previewPage, MEDIA_PATH } from "../src/index.ts";

Deno.test("editor schema: image fields take only the site's media paths; gallery and hero picture render", () => {
  const { site, pages } = siteFor("general");
  const img = "/media/0123456789abcdef0123456789abcdef.webp";
  assert.ok(MEDIA_PATH.test(img));
  const home = pages.find((p) => p.slug === "")!;
  home.draft.sections.unshift({ id: "g1", type: "gallery", version: 1, content: {
    title: { ar: "من العيادة" }, images: [{ src: img, alt: { ar: "الاستقبال" } }],
  } });
  const hero = home.draft.sections.find((s) => s.type === "hero")!;
  hero.content.image = img;
  assert.deepEqual(validateSite(site, pages).errors, []);
  const html = file(render(site, pages, DATA), "index.html");
  assert.ok(html.includes(`<img src="${img}" alt="الاستقبال"`));
  // v2: the v1 hero picture is an image element (decorative, eager: it is above the fold).
  assert.match(html, new RegExp(`<figure class="e e-image[^"]*"><img src="${img}" alt="" width="640" height="480"`));
  for (const bad of ["https://evil.example/x.webp", "javascript:alert(1)", "/media/../x.webp", "/media/abc.svg", "data:image/svg+xml,<svg/>"]) {
    hero.content.image = bad;
    assert.ok(validateSite(site, pages).errors.some((e) => e.code === "bad_image"), bad);
  }
});

Deno.test("editor preview: section HTML is the published page's own markup", () => {
  const { site, pages } = siteFor("dental");
  const files = render(site, pages, DATA, { pageCodes: PAGE_CODES, preview: true });
  const home = file(files, "index.html");
  const pv = previewSections(site, pages, DATA, "", "ar", { pageCodes: PAGE_CODES });
  assert.equal(pv.dir, "rtl");
  assert.equal(pv.css, file(files, "assets/site.css") + file(files, "assets/pg.css").trimEnd());
  const shown = pv.sections.filter((s) => s.html);
  assert.ok(shown.length >= 5);
  for (const s of shown) assert.ok(home.includes(s.html!), s.id);
  const en = previewPage(site, pages, DATA, "", "en", { pageCodes: PAGE_CODES });
  assert.ok(en.html.includes('lang="en" dir="ltr"') && en.html.includes("noindex"));
  // A draft being typed may be invalid for a moment: the preview still renders, escaped.
  const broken = structuredClone(pages);
  broken[0].draft.sections[0].content.title = { ar: "<script>x</script>" + "ب".repeat(200) };
  // v2: the home page's preview list starts with the site header; the broken section keeps its v1 id.
  const b = previewSections(site, broken, DATA, "", "ar").sections.find((x) => x.id === broken[0].draft.sections[0].id)!.html!;
  assert.ok(!b.includes("<script>") && b.includes("&lt;script&gt;"));
});

Deno.test("booking: own script, config in a data attribute, the request form as fallback, book buttons lead to it", () => {
  for (const key of Object.keys(TEMPLATES_V1)) {
    const { site, pages } = siteFor(key);
    const files = render(site, pages, DATA, { pageCodes: PAGE_CODES, minSeconds: 3 });
    const ar = file(files, "index.html");
    assert.ok(file(files, "assets/booking.js").length > 1000, `${key}: booking script`);
    assert.ok(file(files, "assets/form.js").length > 500, `${key}: form script for the fallback`);
    assert.ok(ar.includes('<script src="assets/booking.js" defer></script>'), key);
    // The steps start hidden; the request form is there and works without the booking script.
    assert.match(ar, /<div class="bk-app" data-syn-booking data-config="\{[^"]*" hidden>/);
    const fb = ar.slice(ar.indexOf('class="bk-fallback"'));
    assert.ok(fb.includes('<form class="rq" data-syn-form') && fb.includes('name="doctor_id"') && fb.includes('name="website"'), key);
    // Hero and dock "book" buttons go to the booking section.
    assert.ok(ar.includes('href="#booking"'), `${key}: book links`);
    // Nothing about availability or patients is in the page.
    assert.ok(!/slots|appointment/i.test(ar.slice(ar.indexOf("data-syn-booking"), ar.indexOf('class="bk-fallback"'))), key);
  }
  // A page without a booking section ships no booking script.
  const { site, pages } = siteFor("general");
  const plain = structuredClone(pages);
  plain[0].draft.sections = plain[0].draft.sections.filter((s) => s.type !== "booking");
  const files = render(site, plain, DATA);
  assert.ok(!files.some((f) => f.path === "assets/booking.js"));
  assert.ok(!file(files, "index.html").includes("booking.js"));
});

Deno.test("booking: owner text and the doctor list stay escaped in the config attribute", () => {
  const { site, pages } = siteFor("general");
  const p = structuredClone(pages);
  const sec = p[0].draft.sections.find((s) => s.type === "booking")!;
  sec.content.title = { ar: `"><script>alert(1)</script>`, en: "x" };
  sec.content.items = ["d1", `d"2`.replace('"', "_")];
  const ar = file(render(site, p, DATA), "index.html");
  const tag = ar.slice(ar.indexOf("<div class=\"bk-app\""), ar.indexOf(">", ar.indexOf("<div class=\"bk-app\"")) + 1);
  assert.ok(!tag.includes("<script") && !/[<>]/.test(tag.slice(1, -1)), "attribute holds no raw < or >");
  assert.ok(ar.includes("&lt;script&gt;alert(1)&lt;/script&gt;"));
  assert.ok(!ar.includes("<script>alert"));
  // Unknown fields and a bad doctor id are refused like any other section.
  const bad = structuredClone(pages);
  bad[0].draft.sections.find((s) => s.type === "booking")!.content.items = ["<x>"];
  assert.throws(() => render(site, bad, DATA), /invalid_site/);
  const bad2 = structuredClone(pages);
  (bad2[0].draft.sections.find((s) => s.type === "booking")!.content as Record<string, unknown>).pick = "exact_time";
  assert.throws(() => render(site, bad2, DATA), /invalid_site/);
});
