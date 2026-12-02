// Spec 025 Phases C–D: picture library logic (uses, view, crop geometry), image sizes in the renderer, library and
// page templates, history helpers, AI page tools. Run with the other tests: `deno test -A test/`.

import nodeAssert from "node:assert/strict";
import type { MediaRow } from "../editor/src/api.ts";
import { draftUses, NO_FOLDER, usesOf, viewOf } from "../editor/src/medialib.ts";
import { aspectCrop, clampCrop, rotatedSize } from "../editor/src/media.ts";
import type { PageDraftV2 } from "../src/index.ts";

const assert = (v: unknown, msg?: string) => nodeAssert.ok(v, msg);
const assertEquals = (a: unknown, b: unknown, msg?: string) => nodeAssert.deepStrictEqual(a, b, msg);

const m = (file: string, o: Partial<MediaRow> = {}): MediaRow =>
  ({ file, url: `/media/${file}`, type: "image/webp", bytes: 1000, width: 2000, height: 1000, at: "2026-12-01T00:00:00Z", ...o });
const A = "a".repeat(32) + ".webp", B = "b".repeat(32) + ".webp", C = "c".repeat(32) + ".jpg";

Deno.test("media library: uses come from the working drafts, rollback versions, blocks and the theme", () => {
  const working: Record<string, PageDraftV2> = {
    p1: { schema: 2, sections: [{ id: "s1", type: "section", style: { desktop: { bg: { img: `/media/${A}` } } }, children: [] }] },
    p2: { schema: 2, sections: [] },
  };
  assertEquals(draftUses(`/media/${A}`, working), ["p1"]);
  // The server's draft use is ignored (the editor's draft is newer); versions and blocks are kept.
  const row = m(A, { refs: [{ src: "draft", ref: "p2", label: "x" }, { src: "version", ref: "7", label: "7" }, { src: "block", ref: "b", label: "Hero" }] });
  assertEquals(usesOf(row, working, {}).map((r) => r.src), ["draft", "version", "block"]);
  assertEquals(usesOf(m(B), working, { logo: `/media/${B}` }).map((r) => r.src), ["theme"]);
  assertEquals(usesOf(m(C), working, {}), []);
});

Deno.test("media library: search, folder, filter and sort", () => {
  const list = [
    m(A, { bytes: 5000, at: "2026-12-01T00:00:00Z", folder: "Team", alt: { ar: "الدكتور" } }),
    m(B, { bytes: 1000, variant_bytes: 9000, at: "2026-12-03T00:00:00Z" }),
    m(C, { bytes: 3000, at: "2026-12-02T00:00:00Z", folder: "team" }),
  ];
  const used = (x: MediaRow) => x.file === A;
  const v = (o: Partial<Parameters<typeof viewOf>[1]>) => viewOf([...list], { q: "", folder: null, filter: "all", sort: "new", used, ...o }).map((x) => x.file[0]);
  assertEquals(v({}), ["b", "c", "a"]);
  assertEquals(v({ sort: "old" }), ["a", "c", "b"]);
  assertEquals(v({ sort: "big" }), ["b", "a", "c"], "variants count in the size");
  assertEquals(v({ folder: "TEAM" }), ["c", "a"], "folders compare without case");
  assertEquals(v({ folder: NO_FOLDER }), ["b"]);
  assertEquals(v({ filter: "used" }), ["a"]);
  assertEquals(v({ filter: "unused" }), ["b", "c"]);
  assertEquals(v({ filter: "noalt" }), ["b", "c"]);
  assertEquals(v({ q: "دكتور" }), ["a"]);
});

Deno.test("media crop: rotation swaps sides; crops stay inside the picture; aspect crops are centred", () => {
  assertEquals(rotatedSize(2000, 1000, 1), { w: 1000, h: 2000 });
  assertEquals(rotatedSize(2000, 1000, 2), { w: 2000, h: 1000 });
  assertEquals(clampCrop({ x: -50, y: 900, w: 3000, h: 400, rot: 0 }, 2000, 1000), { x: 0, y: 600, w: 2000, h: 400, rot: 0 });
  assertEquals(clampCrop({ x: 10, y: 10, w: 2, h: 2, rot: 5 }, 2000, 1000), { x: 10, y: 10, w: 16, h: 16, rot: 1 });
  assertEquals(aspectCrop(1, 2000, 1000, 0), { x: 500, y: 0, w: 1000, h: 1000, rot: 0 });
  assertEquals(aspectCrop(16 / 9, 2000, 1000, 1), { x: 0, y: 719, w: 1000, h: 563, rot: 1 });
  assert(aspectCrop(4 / 3, 1200, 800, 0).w <= 1200);
});

// ------------------------------------------------------------------------------------------------ image sizes (T303)
import { editorCanvas, render } from "../src/index.ts";
import { bgImageSet, sizesAttr, srcsetOf } from "../src/sizes.ts";
import { imageWeight, mediaSizes } from "../editor/src/medialib.ts";

const HERO = "1".repeat(32) + ".webp", SIDE = "2".repeat(32) + ".jpg", BG = "3".repeat(32) + ".webp", OLD = "4".repeat(32) + ".png";
const SIZES = { [HERO]: { w: 2000, h: 1200, v: [480, 960, 1600] }, [SIDE]: { w: 1000, h: 800, v: [480, 960] }, [BG]: { w: 1800, h: 900, v: [480, 960, 1600] } };
const img = (id: string, file: string) => ({ id, type: "image", props: { src: `/media/${file}`, alt: { ar: "صورة" }, w: 10, h: 10 } });
const sec = (id: string, layout: string, cols: unknown[][], style?: unknown) => ({
  id, type: "section", ...(style ? { style } : {}),
  children: [{ id: id + "r", type: "row", props: { layout }, children: cols.map((c, i) => ({ id: `${id}c${i}`, type: "column", children: c })) }],
});

Deno.test("image sizes: srcset, sizes by column share, real width / height, one fetchpriority, lazy below", () => {
  assertEquals(srcsetOf(`/media/${HERO}`, SIZES), `/media/${"1".repeat(32)}-480.webp 480w, /media/${"1".repeat(32)}-960.webp 960w, /media/${"1".repeat(32)}-1600.webp 1600w, /media/${HERO} 2000w`);
  assertEquals(srcsetOf(`/media/${OLD}`, SIZES), null, "an older picture without sizes is used as it is");
  assertEquals(sizesAttr(0.5), "(max-width:639.98px) 100vw, (max-width:1023.98px) 50vw, 600px");
  const draft = {
    schema: 2,
    sections: [
      sec("s1", "1-1", [[img("a1", HERO)], [img("a2", SIDE)]]),
      sec("s2", "1", [[img("b1", OLD)]], { desktop: { bg: { img: `/media/${BG}` } } }),
    ],
  };
  const files = render({ subdomain: "sizes", default_lang: "ar", extra_langs: [] }, [{ slug: "", kind: "home", title: {}, draft } as never], { clinic: { name: { ar: "عيادة" } } } as never, { media: SIZES });
  const html = files.find((f) => f.path === "index.html")!.body;
  const tags = [...html.matchAll(/<img [^>]*>/g)].map((m) => m[0]).filter((t) => t.includes("/media/"));
  assertEquals(tags.length, 3);
  assert(tags[0].includes('srcset="') && tags[0].includes('sizes="(max-width:639.98px) 100vw, (max-width:1023.98px) 50vw, 600px"'), tags[0]);
  assert(tags[0].includes('width="2000" height="1200"') && tags[0].includes('fetchpriority="high"'), "hero: real size, high priority");
  assert(!tags[1].includes("fetchpriority") && !tags[1].includes('loading="lazy"'), "second picture of the first section: eager, normal priority");
  assert(tags[2].includes('loading="lazy"') && !tags[2].includes("srcset"), "below the fold, no sizes: lazy, plain");
  const css = files.find((f) => f.path === "assets/pg.css")!.body;
  assert(css.includes(`image-set(url("/media/${"3".repeat(32)}-1600.webp") 1x,url("/media/${BG}") 2x)`), "desktop background: 1600 then the picture");
  assert(/@media[^{]*639\.98px[^{]*\{[^}]*\.i-s2\{background-image:image-set\(url\("\/media\/3+-480\.webp"\) 1x,url\("\/media\/3+-960\.webp"\) 2x\)/.test(css), "phone gets the 480 / 960 copies");
  assertEquals(bgImageSet(`/media/${OLD}`, SIZES, "phone"), null);
});

Deno.test("image weight: phone bytes use the 960 copy; unknown pictures are flagged", () => {
  const rows = [
    { file: HERO, url: `/media/${HERO}`, type: "image/webp", bytes: 900_000, width: 2000, height: 1200, variants: [{ w: 480, file: "x", bytes: 40_000, width: 480, height: 288 }, { w: 960, file: "y", bytes: 120_000, width: 960, height: 576 }] },
    { file: SIDE, url: `/media/${SIDE}`, type: "image/jpeg", bytes: 400_000, width: 1000, height: 800 },
  ];
  const d = { schema: 2 as const, sections: [sec("s1", "1-1", [[img("a1", HERO)], [img("a2", SIDE), img("a3", OLD)]])] } as unknown as PageDraftV2;
  const w = imageWeight(d, rows);
  assertEquals(w.phone, 120_000 + 400_000);
  assertEquals(w.files.find((f) => f.file === OLD)?.known, false);
  assertEquals(mediaSizes(rows)[HERO], { w: 2000, h: 1200, v: [480, 960] });
});

// ------------------------------------------------------------------------------------------------ library (T203)
import { LIBRARY_ALL, LIBRARY_C, PAGE_TEMPLATES, validateSite } from "../src/index.ts";
import { searchLibrary } from "../editor/src/libsearch.ts";
import type { LibraryRow } from "../editor/src/api.ts";

Deno.test("library: at least 40 valid designs, unique keys and ids, every purpose and vertical covered", () => {
  assert(LIBRARY_ALL.length >= 40, `${LIBRARY_ALL.length} designs`);
  assert(LIBRARY_C.length >= 24);
  assertEquals(new Set(LIBRARY_ALL.map((e) => e.key)).size, LIBRARY_ALL.length);
  const ids = LIBRARY_ALL.flatMap((e) => JSON.stringify(e.section).match(/"id":"[a-z0-9]+"/g) ?? []);
  assertEquals(new Set(ids).size, ids.length, "ids are unique across the library");
  const site = { subdomain: "check", default_lang: "ar", extra_langs: ["en"] };
  for (const e of LIBRARY_ALL) {
    const r = validateSite(site, [{ slug: "", kind: "home", title: {}, draft: { schema: 2, sections: [e.section] } },
      { slug: "privacy", kind: "page", title: {}, draft: { schema: 2, sections: [] } }] as never);
    assert(r.ok, `${e.key}: ${JSON.stringify(r.errors.slice(0, 2))}`);
    assert(!JSON.stringify(e.section).includes("/media/"), `${e.key} needs no picture`);
    assert(e.name.ar && e.name.en);
  }
  const cats = new Set(LIBRARY_ALL.map((e) => e.category));
  for (const c of ["hero", "services", "doctors", "trust", "offer", "social", "faq", "steps", "contact", "cta", "header", "footer"]) assert(cats.has(c), c);
  for (const v of ["dental", "derma", "pediatrics", "physio"]) assert(LIBRARY_ALL.some((e) => e.vertical === v), v);
});

Deno.test("library: search by words in Arabic or English, purpose and vertical", () => {
  const rows = LIBRARY_ALL as unknown as LibraryRow[];
  assert(searchLibrary(rows, "أسعار", "", "").some((r) => r.key === "price_table"));
  assert(searchLibrary(rows, "carousel", "", "").some((r) => r.key === "doctors_carousel"));
  assert(searchLibrary(rows, "hero", "", "").length >= 8);
  assert(searchLibrary(rows, "", "", "physio").every((r) => r.vertical === "physio"));
  assert(searchLibrary(rows, "", "", "general").every((r) => !r.vertical));
  assertEquals(searchLibrary(rows, "", "footer", "").map((r) => r.key).sort(), ["footer_columns", "footer_minimal"]);
  assertEquals(searchLibrary(rows, "zzzz", "", ""), []);
});

Deno.test("page templates: nine valid pages, three offer landings, a thank-you page hidden from Google", () => {
  assertEquals(PAGE_TEMPLATES.length, 9);
  assertEquals(PAGE_TEMPLATES.filter((t) => t.kind === "landing").length, 3);
  assertEquals(PAGE_TEMPLATES.find((t) => t.key === "p_thanks")?.draft.page?.noindex, true);
  for (const t of PAGE_TEMPLATES) {
    const r = validateSite({ subdomain: "check", default_lang: "ar", extra_langs: ["en"] }, [
      { slug: "", kind: "home", title: {}, draft: { schema: 2, sections: [] } }, { slug: "privacy", kind: "page", title: {}, draft: { schema: 2, sections: [] } },
      { slug: t.slug, kind: t.kind, title: t.title, draft: t.draft }] as never);
    assert(r.ok, `${t.key}: ${JSON.stringify(r.errors.slice(0, 2))}`);
  }
});

Deno.test("library SQL (20270404010100 refresh) is in sync with the designs and templates", async () => {
  const { generatedSqlRefresh } = await import("../build_sql.ts");
  const mig = await Deno.readTextFile(new URL("../../supabase/migrations/20270404010100_builder_v2_library_refresh.sql", import.meta.url));
  assert(mig.trimEnd().endsWith(generatedSqlRefresh().trimEnd()), "regenerate: deno run --allow-read build_sql.ts refresh");
  assert(!/\b(delete|drop|truncate)\b/i.test(mig.replace(/^--.*$/gm, "").replace(/\$j\$[^]*?\$j\$/g, "")), "non-destructive");
});

// ------------------------------------------------------------------------------------------------ library refresh
import { FAMILIES, SAMPLES, samplePath, samplesIn } from "../src/index.ts";
import { MEDIA_PATH, isImagePath } from "../src/schema.ts";

Deno.test("library refresh: three style families, each at least a quarter of the designs; varied backgrounds", () => {
  const n: Record<string, number> = {};
  for (const e of LIBRARY_ALL) n[e.family] = (n[e.family] ?? 0) + 1;
  assertEquals(Object.keys(n).sort(), Object.keys(FAMILIES).sort());
  for (const k of Object.keys(FAMILIES)) assert(n[k] >= LIBRARY_ALL.length / 4, `${k}: ${n[k]}`);
  // Background treatments in use: tint, pattern, glow, colour band, dark band, picture with overlay, gradient.
  const all = JSON.stringify(LIBRARY_ALL.map((e) => e.section));
  for (const s of ['"dots"', '"grid"', '"glow"', '"split"', '"color":"soft"', '"color":"text"', '"img":"/_lib/samples/', '"grad":']) assert(all.includes(s), s);
  // Only palette tokens for colours (a neutral dark overlay hex is the one exception).
  const hexes = [...all.matchAll(/"#[0-9a-fA-F]{6}"/g)].map((m) => m[0]);
  assert(hexes.every((h) => h === '"#0b1f2a"'), hexes.join());
});

Deno.test("sample pictures: valid paths for the validator and the renderer, never a site's media, found on a page", () => {
  for (const name of Object.keys(SAMPLES)) {
    assert(isImagePath(samplePath(name)), name);
    assert(!MEDIA_PATH.test(samplePath(name)));
  }
  assert(!isImagePath("/_lib/samples/unknown_name.webp"), "unknown samples are refused");
  assert(!isImagePath("/_lib/samples/../x.webp"));
  const hero = LIBRARY_ALL.find((e) => e.key === "hero_image_end")!;
  assertEquals(samplesIn(hero.section), [samplePath("clinic_room")]);
  const r = render({ subdomain: "elmagd", default_lang: "ar", extra_langs: [] } as never,
    [{ slug: "", kind: "home", title: {}, draft: { schema: 2, sections: [hero.section] } }, { slug: "privacy", kind: "page", title: {}, draft: { schema: 2, sections: [] } }] as never,
    { clinic: { name: { ar: "ع" }, logo_url: null, brand: null }, phone: null, whatsapp: null, show_prices: false, currency: "EGP", branches: [], doctors: [], services: [] } as never);
  const html = String(r.find((f) => f.path === "index.html")!.body);
  assert(html.includes(`src="${samplePath("clinic_room")}"`), "the sample is drawn");
  assert(html.includes('width="1600" height="1000"'), "with its real size");
});

// ------------------------------------------------------------------------------------------------ inline parts
import { getPath, setPath } from "../editor/src/paths.ts";

Deno.test("inline parts: prop paths read and write one text of a list item without touching the others", () => {
  const items = [{ title: { ar: "أ" }, body: { ar: "١" } }, { title: { ar: "ب" }, body: { ar: "٢" } }];
  assertEquals(getPath({ items }, "items.1.title"), { ar: "ب" });
  const next = setPath(items, ["1", "title"], { ar: "ب٢", en: "B" }) as typeof items;
  assertEquals(next[1], { title: { ar: "ب٢", en: "B" }, body: { ar: "٢" } });
  assert(next[0] === items[0], "untouched items are shared");
  assertEquals(items[1].title, { ar: "ب" }, "the original is not changed");
  assertEquals((setPath(items, ["0", "body"], undefined) as typeof items)[0], { title: { ar: "أ" } });
});

Deno.test("inline parts: the editor canvas marks card / list / FAQ / tabs texts; the published page does not", () => {
  const sec = { id: "s1", type: "section", children: [{ id: "r1", type: "row", props: { layout: "1" }, children: [{ id: "c1", type: "column", children: [
    { id: "k1", type: "card", props: { title: { ar: "عنوان" }, text: { ar: "نص" } } },
    { id: "l1", type: "list", props: { items: [{ text: { ar: "" } }, { text: { ar: "بند" } }] } },
    { id: "a1", type: "accordion", props: { items: [{ title: { ar: "س" }, body: { ar: "ج" } }] } },
    { id: "t1", type: "tabs", props: { items: [{ label: { ar: "تاب" }, body: { ar: "محتوى" } }] } },
  ] }] }] };
  const site = { subdomain: "parts", default_lang: "ar", extra_langs: [] };
  const pages = [{ slug: "", kind: "home", title: {}, draft: { schema: 2, sections: [sec] } }] as never;
  const c = editorCanvas(site, pages, { clinic: { name: { ar: "ع" } } } as never, "", "ar");
  const html = c.sections.map((x) => x.html).join("");
  for (const f of ["title", "text", "items.1.text", "items.0.title", "items.0.body", "items.0.label"]) assert(html.includes(`data-ed-f="${f}"`), f);
  assert(!html.includes('data-ed-f="items.0.text"'), "an empty list item has no part");
  const pub = render(site, pages, { clinic: { name: { ar: "ع" } } } as never).find((f) => f.path === "index.html")!.body;
  assert(!pub.includes("data-ed-f"));
});

// ------------------------------------------------------------------------------------------------ sections cap
import { LIMITS } from "../src/index.ts";
import { reMint as reMintTree } from "../editor/src/tree.ts";
import { DATA as ELMAGD } from "./fixtures/elmagd.ts";

Deno.test("sections cap: 60 library sections are a valid page, render fast and stay under the 200 KB budget", () => {
  assertEquals(LIMITS.sections, 60);
  const lib = LIBRARY_ALL.filter((e) => !["header", "footer", "advanced"].includes(e.category));
  const used = new Set<string>();
  const sections = Array.from({ length: 60 }, (_, i) => {
    const s = reMintTree(lib[i % lib.length].section, used);
    if (s.props) delete (s.props as Record<string, unknown>).anchor;
    return s;
  });
  const pages = [{ slug: "", kind: "home", title: {}, draft: { schema: 2, sections } }] as never;
  const site = { subdomain: "capcheck", default_lang: "ar", extra_langs: ["en"] };
  const t0 = performance.now();
  editorCanvas(site, pages, ELMAGD, "", "ar");
  assert(performance.now() - t0 < 500, "canvas render of 60 sections");
  const files = render(site, pages, ELMAGD);
  const bytes = new TextEncoder().encode(files.find((f) => f.path === "index.html")!.body).length + new TextEncoder().encode(files.find((f) => f.path === "assets/pg.css")!.body).length;
  assert(bytes < LIMITS.pageBytes, `${bytes} bytes`);
  const bad = { schema: 2, sections: [...sections, ...sections.slice(0, 1).map((s) => reMintTree(s, used))] };
  assert(!validateSite(site, [{ slug: "", kind: "home", title: {}, draft: bad }] as never).ok, "61 sections are refused");
});

// ------------------------------------------------------------------------------------------------ AI (Phase C)
import { aiDesignExamples, AI_PAGE_EXAMPLES, aiRestyleUser, aiSectionUserV2, aiSystemRestyle, cleanAiPageV2, cleanAiRestyle } from "../src/ai2.ts";

Deno.test("AI page: library designs become structure examples with every text blanked", () => {
  for (const keys of Object.values(AI_PAGE_EXAMPLES)) for (const k of keys) assert(LIBRARY_ALL.some((e) => e.key === k), k);
  const secs = AI_PAGE_EXAMPLES.landing.map((k) => LIBRARY_ALL.find((e) => e.key === k)!.section);
  const ex = aiDesignExamples(secs, 7000);
  assert(ex.length > 500 && ex.length <= 7000 + 2000);
  assert(!/[؀-ۿ]/.test(ex), "no Arabic text left");
  assert(ex.includes('"layout"') && ex.includes('"style"') && ex.includes("…"));
  const user = aiSectionUserV2({ langs: ["ar", "en"], prompt: "عرض تبييض", data: ELMAGD, image: `/media/${HERO}`, kind: "landing",
    imageInfo: { w: 2000, h: 1000, alt: "ابتسامة <<<x>>>" }, examples: ex });
  assert(user.includes("2000×1000 px") && user.includes("wide: suits a background") && !user.includes("<<<x"));
  assert(user.includes("DESIGN EXAMPLES"));
  // A page answer built like the library (its ids replaced) passes the same check, with the picture the owner chose.
  const raw = { title: { ar: "عرض", en: "Offer" }, sections: [structuredClone(LIBRARY_ALL.find((e) => e.key === "hero_center_form")!.section), structuredClone(LIBRARY_ALL.find((e) => e.key === "faq_centered")!.section)] };
  (raw.sections[0].style!.desktop as Record<string, unknown>).bg = { img: `/media/${HERO}`, overlay: "black", ov: 45 };
  const r = cleanAiPageV2(raw, ["ar", "en"], "landing", `/media/${HERO}`);
  assert(r.ok && r.value!.draft.sections.length === 2);
  assertEquals(r.value!.draft.sections[0].style?.desktop?.bg?.img, `/media/${HERO}`);
  const other = cleanAiPageV2(raw, ["ar", "en"], "landing", null);
  assert(other.ok && !other.value!.draft.sections[0].style?.desktop?.bg?.img, "a picture the owner did not pick is dropped");
});

Deno.test("AI restyle: styles change, texts / pictures / structure / ids stay; phone version touches phone and tablet only", () => {
  const sec = structuredClone(LIBRARY_ALL.find((e) => e.key === "services_featured")!.section);
  (sec.style!.desktop as Record<string, unknown>).bg = { img: `/media/${HERO}` };
  const ids: string[] = [];
  const walk = (n: typeof sec) => { ids.push(n.id); (n.children ?? []).forEach(walk); };
  walk(sec);
  const texts = (n: unknown): string => JSON.stringify(n).match(/"(ar|en)":"[^"]*"/g)!.join("|");
  const r = cleanAiRestyle({ section: { tone: "dark", width: "huge" }, styles: { [ids[0]]: { desktop: { pt: 11, pb: 11, bg: { grad: { from: "primary", to: "accent", angle: 120 } }, bogus: 1 }, anim: "fade-up" },
    [ids[2]]: { desktop: { r: "xl", sh: "lg", bg: { color: "surface" } } }, nope: { desktop: { pt: 1 } } } }, sec, "style", ["ar", "en"]);
  assert(r.ok, JSON.stringify(r.notes));
  const out = r.value!;
  assertEquals(texts(out), texts(sec), "texts unchanged");
  const ids2: string[] = [];
  const walk2 = (n: typeof sec) => { ids2.push(n.id); (n.children ?? []).forEach(walk2); };
  walk2(out);
  assertEquals(ids2, ids, "same nodes");
  assertEquals(out.props?.tone, "dark");
  assertEquals(out.props?.width, sec.props?.width, "a bad width is ignored");
  assertEquals(out.style?.desktop?.bg?.img, `/media/${HERO}`, "the section's picture is kept");
  assert(!("bogus" in (out.style!.desktop as Record<string, unknown>)));
  const m = cleanAiRestyle({ phone: { [ids[0]]: { pt: 7, pb: 7, align: "center" } }, desktop: { [ids[0]]: { pt: 0 } } }, sec, "mobile", ["ar", "en"]);
  assert(m.ok);
  assertEquals(m.value!.style?.desktop, sec.style?.desktop, "desktop untouched");
  assertEquals(m.value!.style?.phone, { pt: 7, pb: 7, align: "center" });
  assert(!cleanAiRestyle({ styles: {} }, sec, "style", ["ar", "en"]).ok, "nothing to change → try again");
  assert(aiSystemRestyle("mobile").includes("without touching desktop") && aiRestyleUser({ section: sec, mode: "style", prompt: "أفخم" }).includes(ids[0]));
});

// ------------------------------------------------------------------------------------------------ rollback answers
import { ROLLBACK_TIMEOUT_MS, rollbackOutcome } from "../editor/src/rollback.ts";

Deno.test("rollback through the app: done, failed with a code, a cancel is quiet, other messages ignored, 60 s limit", () => {
  assertEquals(rollbackOutcome({ type: "rolled_back" }), "done");
  assertEquals(rollbackOutcome({ type: "rollback_failed", code: "not_allowed" }), "failed");
  assertEquals(rollbackOutcome({ type: "rollback_failed", code: "cancelled" }), "quiet");
  assertEquals(rollbackOutcome({ type: "published" }), null);
  assertEquals(ROLLBACK_TIMEOUT_MS, 60_000);
});
