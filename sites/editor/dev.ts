// Local fixture server for the editor (no database, no Cloudflare): `node editor/dev.ts` after `npm run build`, then
// open http://localhost:8787/_editor/. Serves the built editor with the production CSP and answers the /_admin/*
// routes from memory with the fake Elmagd-like clinic (test/fixtures/elmagd.ts). Used for the screenshots and the
// Playwright run of the builder (test/browser/editor_e2e.mjs). Spec 025 routes: library, blocks, storage, media
// details, custom code check / preview (served here from memory), «ابنيلي سكشن» (a recorded live answer, cleaned by
// the same check as sites-ai).
const here = dirname(fileURLToPath(import.meta.url));
const AI_SECTION = JSON.parse(readFileSync(join(here, "../test/fixtures/ai_live_section.json"), "utf8")).answer;

import { createServer } from "node:http";
import { randomBytes } from "node:crypto";
import { DEFAULT_LANGUAGES } from "../src/index.ts";
import { DATA as DATA0, PAGE_CODES, siteFor } from "../test/fixtures/elmagd.ts";
import { DATA_GAPS } from "../test/fixtures/gaps.ts";
import { PHOTOS, PHOTO_ALT } from "../src/library/photos.ts";
// Spec 026 gaps: `GAPS=1` starts with the doctors' profiles and the proof data filled in; the routes below edit it.
const DATA = structuredClone(process.env.GAPS === "1" ? DATA_GAPS : DATA0);
import { EDITOR_FILES, EDITOR_HTML } from "./dist/assets.ts";
import { existsSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { LIBRARY_ALL, PAGE_TEMPLATES, codeDoc, editorCanvas, samplePath } from "../src/index.ts";
import type { Node } from "../src/index.ts";
import { cleanAiPageV2, cleanAiRestyle, cleanAiSectionV2 } from "../src/ai2.ts";
import { checkPage, EDITOR_CSP } from "../worker/editor_routes.ts";
import { cleanImage, MEDIA_EXT } from "../worker/media.ts";
import { cleanAiDraft, cleanAiSection } from "../src/ai.ts";

// A stubbed model answer (no Gemini call in the fixture): passed through the same check as sites-ai.
const AI_STUB = {
  title: { ar: "عرض تبييض ديسمبر", en: "December whitening offer" },
  sections: [
    { type: "hero", content: { title: { ar: "ابتسامة أفتح قبل رأس السنة", en: "A brighter smile before New Year" },
      subtitle: { ar: "جلسة تبييض في {clinic} بإشراف طبيب، وتعرف السعر قبل ما تبدأ. نتيجة مضمونة 100%.", en: "A whitening session at {clinic}, with the price before you start." },
      button: "whatsapp", button_label: { ar: "كلمنا واتساب", en: "WhatsApp us" } } },
    { type: "offer", content: { title: { ar: "خصم ديسمبر على التبييض", en: "December whitening discount" },
      body: { ar: "العرض لحد آخر ديسمبر. احجز ميعادك وهنأكدلك على واتساب.", en: "Until the end of December. Book and we confirm on WhatsApp." }, until: "2026-12-31" } },
    { type: "faq", content: { title: { ar: "أسئلة بتتسأل كتير", en: "Common questions" }, items: [
      { question: { ar: "التبييض بيوجع؟", en: "Does whitening hurt?" }, answer: { ar: "ممكن حساسية بسيطة يوم أو اتنين، والطبيب هيشرحلك قبل الجلسة.", en: "Some sensitivity for a day or two; the doctor explains before the session." } },
      { question: { ar: "الجلسة بتاخد قد إيه؟", en: "How long is a session?" }, answer: { ar: "حوالي ساعة.", en: "About an hour." } }] } },
    { type: "booking", content: { title: { ar: "احجز جلستك", en: "Book your session" } } },
    { type: "whatsapp", content: { label: { ar: "اسألنا على واتساب", en: "Ask us on WhatsApp" } } },
    { type: "raw_html", content: { html: "<script>alert(1)</script>" } },
  ],
};

const PORT = Number(process.env.PORT ?? 8787);
const { site, pages } = siteFor(process.env.TEMPLATE ?? "dental");
const state = {
  site: { id: "fixture", subdomain: site.subdomain, root_domain: "bondxtech.com", default_lang: site.default_lang,
    extra_langs: site.extra_langs, theme: site.theme ?? {}, settings: site.settings ?? {}, state: "live", live_version: 3, draft_rev: 1 },
  pages: pages.map((p, i) => ({ id: `00000000-0000-4000-8000-00000000000${i}`, slug: p.slug, kind: p.kind, title: p.title, position: i, draft: p.draft, rev: 1 })),
  media: [] as Record<string, any>[],
  folders: [] as string[],
  /** Published versions (pages snapshots) that can still be rolled back to; version 3 = the pages at start. */
  versions: [] as { number: number; pages: unknown; published_at: string; by: string }[],
  history: [] as Record<string, any>[],
  consents: [] as Record<string, unknown>[],
  quota: { day_used: 2, day_max: 10, month_used: 7, month_max: 40, left: 8 },
  blocks: [] as Record<string, unknown>[],
  codes: new Map<string, string>(),
};
const files = new Map<string, { type: string; body: Uint8Array }>();
state.versions.push({ number: 2, pages: [], published_at: "2026-11-20T10:00:00Z", by: "Dr. Magd" });
state.versions.push({ number: 3, pages: structuredClone(state.pages.map((p) => ({ slug: p.slug, kind: p.kind, title: p.title, draft: p.draft }))), published_at: "2026-11-30T10:00:00Z", by: "Dr. Magd" });
const MEDIA_RE = /\/media\/([0-9a-f]{32}\.(?:webp|jpg|png))/g;
/** Same rules as SQL `_site_media_refs`: saved drafts, rollback versions, theme, saved blocks. */
function refsOf(): Map<string, { src: string; ref: string; label: string }[]> {
  const out = new Map<string, { src: string; ref: string; label: string }[]>();
  const add = (text: string, src: string, ref: string, label: string) => {
    for (const m of new Set([...text.matchAll(MEDIA_RE)].map((x) => x[1]))) {
      const l = out.get(m) ?? [];
      l.push({ src, ref, label });
      out.set(m, l);
    }
  };
  for (const p of state.pages) add(JSON.stringify(p.draft), "draft", p.id, p.slug || "/");
  for (const v of state.versions.slice(-20)) add(JSON.stringify(v.pages), "version", String(v.number), String(v.number));
  add(JSON.stringify(state.site.theme), "theme", "theme", "theme");
  for (const b of state.blocks) add(JSON.stringify(b.node), "block", String(b.id), String(b.name));
  return out;
}
const mediaBytes = () => state.media.reduce((a, m) => a + m.bytes + (m.variant_bytes ?? 0), 0);
function folderList() {
  const names = new Map<string, string>();
  for (const f of state.folders) names.set(f.toLowerCase(), f);
  for (const m of state.media) if (m.folder) names.set(String(m.folder).toLowerCase(), names.get(String(m.folder).toLowerCase()) ?? m.folder);
  return [...names.values()].sort().map((name) => ({ name, count: state.media.filter((m) => String(m.folder ?? "").toLowerCase() === name.toLowerCase()).length }));
}

const send = (res: import("node:http").ServerResponse, status: number, body: unknown, type = "application/json", extra: Record<string, string> = {}) => {
  res.writeHead(status, { "content-type": type, "cache-control": "no-store", ...extra });
  res.end(typeof body === "string" || body instanceof Uint8Array ? body : JSON.stringify(body));
};

/** Sample, clearly labelled content for consent widgets in thumbnails only (the library rows stay empty). */
function sampleFill(n: Node): Node {
  const c = structuredClone(n);
  const walk = (x: Node) => {
    if (x.type === "testimonials") x.props = { ...x.props, items: [1, 2, 3].map((i) => ({ text: { ar: "مثال لرأي مريض يظهر هنا بعد موافقته المسجّلة.", en: "A sample review shown here after recorded consent." }, name: { ar: `مثال ${i}`, en: `Sample ${i}` }, consented: true })) };
    if (x.type === "before_after") x.props = { ...x.props, pairs: [1, 2].map(() => ({ before: samplePath("before"), after: samplePath("after"), caption: { ar: "مثال توضيحي", en: "Sample" }, consent: "00000000-0000-4000-8000-000000000000" })) };
    for (const k of x.children ?? []) walk(k);
  };
  walk(c);
  return c;
}
/** Thumbnails are drawn in one neutral platform palette (the editor's live previews use the clinic's own). */
const THUMB_THEME = { palette: "teal", font: "cairo", corners: "round", style: "classic", buttons: "solid", colors: { primary: "#0f766e", accent: "#6d28d9" } };
function thumbDoc(key: string, mode = ""): string {
  const e = LIBRARY_ALL.find((x) => x.key === key);
  const t = PAGE_TEMPLATES.find((x) => x.key === key);
  const slot = e && (e.category === "header" || e.category === "footer") ? e.category : null;
  const sections = slot ? [] : e ? [sampleFill(e.section)] : t ? t.draft.sections.map(sampleFill) : [];
  const pages = state.pages.map((x) => ({ slug: x.slug, kind: x.kind, title: x.title,
    draft: { schema: 2, sections: x.slug === "" ? sections : [], ...(slot && x.slug === "" ? { [slot]: e!.section } : {}) } }));
  // Spec 026: a design is drawn in its own theme (its `theme` key), else the neutral thumbnail theme.
  const own = e?.theme ?? (t as { theme?: { pack?: string } } | undefined)?.theme?.pack;
  const site = mode === "clinic" ? state.site : own ? { ...state.site, theme: { pack: own } } : { ...state.site, theme: THUMB_THEME };
  const r = editorCanvas(site as never, pages as never, DATA, "", "ar", { languages: DEFAULT_LANGUAGES, rootDomain: "bondxtech.com" });
  const body = (slot === "header" ? r.header ?? "" : slot === "footer" ? r.footer ?? "" : r.sections.map((x) => x.html).join(""))
    .replace(/<iframe\b[^>]*>(?:<\/iframe>)?/g, "");
  // Placeholders a thumbnail cannot avoid (a map frame, an empty picture slot) look like soft, finished panels.
  const ph = `.ed-ph{display:flex!important;align-items:center;justify-content:center;min-height:120px;border-radius:16px;background:linear-gradient(135deg,#e7eef0,#d4e0e3);color:#64748b;font:600 15px system-ui}
.ed-ph[data-ed-ph="image"]{min-height:320px}.ed-ph[data-ed-ph="map"]{min-height:360px}
.ed-ph.ed-poster{position:relative;overflow:hidden;aspect-ratio:16/9;padding:0;background:#0f172a}.ed-ph.ed-poster img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.ed-ph.ed-poster::after{content:"";position:relative;width:84px;height:84px;border-radius:50%;background:var(--p) url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'%3E%3Cpath d='M8 5v14l11-7z' fill='white'/%3E%3C/svg%3E") center/40px no-repeat;box-shadow:0 12px 30px -10px rgba(0,0,0,.6)}
.emb.map{background:linear-gradient(135deg,#e7eef0,#d4e0e3)}
.an{opacity:1!important;transform:none!important}body{margin:0}#thumb{display:flow-root}`;
  return `<!doctype html><html lang="${r.lang}" dir="${r.dir}"><head><meta charset="utf-8"><style>${r.css}${ph}</style></head><body class="${r.bodyClass}"><div id="thumb">${body}</div></body></html>`;
}
const FAMILY_AR: Record<string, string> = { clean: "نظيف وبسيط", bold: "جريء وملوّن", soft: "ناعم ومدوّر" };
const CAT_AR: Record<string, string> = { hero: "واجهة", services: "خدمات", doctors: "أطباء", stats: "أرقام", offer: "عروض", trust: "ثقة", faq: "أسئلة",
  social: "آراء ونتايج", steps: "خطوات", contact: "تواصل", cta: "دعوة للحجز", content: "محتوى", header: "هيدر", footer: "فوتر", advanced: "متقدم" };
function contactSheet(): string {
  const cards = LIBRARY_ALL.map((e) => `<figure><img src="/_lib/${e.key}.webp" alt=""><figcaption><b>${e.name.ar}</b><span>${CAT_AR[e.category] ?? e.category} · <i class="f-${e.family}">${FAMILY_AR[e.family]}</i>${e.vertical ? " · " + e.vertical : ""}</span></figcaption></figure>`).join("");
  return `<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><style>@font-face{font-family:Cairo;font-weight:700;src:url(/_fonts/cairo-arabic-700-normal.woff2)}@font-face{font-family:Cairo;font-weight:400;src:url(/_fonts/cairo-arabic-400-normal.woff2)}
body{margin:0;padding:28px 24px;background:#eef1f5;font-family:Cairo,system-ui;width:1392px}
h1{margin:0 0 4px;font-size:24px}p.sub{margin:0 0 18px;color:#64748b;font-size:14px}.g{columns:3;column-gap:18px}
figure{break-inside:avoid;margin:0 0 18px;background:#fff;border-radius:12px;overflow:hidden;box-shadow:0 1px 3px rgba(15,23,42,.12)}
img{display:block;width:100%;height:auto}figcaption{padding:8px 12px 10px;font-size:14px;display:grid;gap:1px}figcaption span{color:#64748b;font-size:12px}
i{font-style:normal;font-weight:700}.f-clean{color:#0f766e}.f-bold{color:#6d28d9}.f-soft{color:#be185d}</style></head>
<body><h1>مكتبة السكشنات الجاهزة · ${LIBRARY_ALL.length} تصميم</h1><p class="sub">ثلاث عائلات ستايل: نظيف وبسيط · جريء وملوّن · ناعم ومدوّر — بألوان محايدة للمنصة؛ المحرر بيلوّنها بألوان العيادة.</p><div class="g">${cards}</div></body></html>`;
}

createServer(async (req, res) => {
  const url = new URL(req.url ?? "/", `http://localhost:${PORT}`);
  const p = url.pathname;
  const chunks: Buffer[] = [];
  for await (const c of req) chunks.push(c as Buffer);
  const raw = Buffer.concat(chunks);
  const b = raw.length && (req.headers["content-type"] ?? "").startsWith("application/json") ? JSON.parse(raw.toString()) : {};
  if (p === "/_editor/") return send(res, 200, EDITOR_HTML.replace("__CSRF__", "dev"), "text/html; charset=utf-8", { "content-security-policy": EDITOR_CSP });
  const asset = /^\/_editor\/assets\/([a-zA-Z0-9_-]+\.(?:js|css))$/.exec(p)?.[1];
  if (asset && EDITOR_FILES[asset]) return send(res, 200, EDITOR_FILES[asset].body, EDITOR_FILES[asset].type);
  const font = /^\/_fonts\/([a-z0-9-]+\.woff2)$/.exec(p)?.[1];
  if (font) {
    try {
      let f = join(here, "../fonts", font);
      if (!existsSync(f)) f = join(here, "../fonts/v3", font);
      return send(res, 200, readFileSync(f), "font/woff2", { "cache-control": "max-age=3600" });
    } catch {
      return send(res, 404, { code: "not_found" });
    }
  }
  if (p.startsWith("/_code/") && state.codes.has(p)) {
    return send(res, 200, state.codes.get(p)!, "text/html; charset=utf-8", { "content-security-policy": "sandbox allow-scripts allow-forms allow-popups" });
  }
  // Library thumbnails (the Worker serves R2 platform/library/<key>.webp): from THUMBS_DIR when set.
  const smp = /^\/_lib\/samples\/([a-z0-9_]{2,40})\.webp$/.exec(p)?.[1];
  if (smp) {
    const f = join(here, "../samples/out", `${smp}.webp`);
    return existsSync(f) ? send(res, 200, readFileSync(f), "image/webp", { "cache-control": "max-age=3600" }) : send(res, 404, { code: "not_found" });
  }
  const lib = /^\/_lib\/([a-z0-9_]{2,40})\.webp$/.exec(p)?.[1];
  if (lib) {
    const f = join(process.env.THUMBS_DIR ?? "/nonexistent", `${lib}.webp`);
    return existsSync(f) ? send(res, 200, readFileSync(f), "image/webp") : send(res, 404, { code: "not_found" });
  }
  // A library design (or a page template) drawn alone at desktop width, for the thumbnail script.
  const th = /^\/_thumb\/([a-z0-9_]{2,40})$/.exec(p)?.[1];
  if (th) return send(res, 200, thumbDoc(th, url.searchParams.get("palette") ?? ""), "text/html; charset=utf-8");
  if (p === "/_thumbs") return send(res, 200, contactSheet(), "text/html; charset=utf-8");
  if (p.startsWith("/media/") && files.has(p)) return send(res, 200, files.get(p)!.body, files.get(p)!.type);
  if (p.startsWith("/_admin/") && req.headers["x-csrf"] !== "dev") return send(res, 403, { code: "csrf" });
  // Spec 026 gaps: doctors' website profiles, proof data, and a stubbed photo search (no Unsplash call here).
  if (p === "/_admin/profiles" && req.method === "GET") {
    return send(res, 200, { doctors: DATA.doctors.map((d) => {
      const x = d as typeof d & Record<string, unknown>;
      const has = ["photo", "stock", "creds", "langs", "bio", "featured", "since"].some((k) => x[k] !== undefined);
      return { id: d.id, name: d.name, title_app: d.title, shown_online: true, profile: has ? { photo: x.photo ?? null, stock: x.stock ?? null, fx: x.fx ?? 50, fy: x.fy ?? 35,
        title: d.title ?? {}, creds: x.creds ?? [], langs: x.langs ?? [], bio: x.bio ?? {}, featured: x.featured === true, since: x.since ?? null, sort: 100 } : null };
    }) });
  }
  const pf = /^\/_admin\/profiles\/([a-z0-9-]{1,36})$/.exec(p);
  if (pf && req.method === "PUT") {
    const d = DATA.doctors.find((x) => x.id === pf[1]) as (typeof DATA.doctors)[number] & Record<string, unknown> | undefined;
    if (!d) return send(res, 404, { code: "not_found" });
    const pr = b.profile ?? {};
    for (const k of ["photo", "stock", "fx", "fy", "creds", "langs", "bio", "featured", "since"]) d[k] = pr[k] ?? undefined;
    if (pr.title && Object.values(pr.title).some(Boolean)) d.title = pr.title;
    return send(res, 200, { doctor: d.id, ...pr });
  }
  if (p === "/_admin/proof" && req.method === "GET") return send(res, 200, { proof: DATA.proof ?? {}, branches: DATA.branches.map((x) => ({ id: x.id, name: x.name })) });
  if (p === "/_admin/proof" && req.method === "PUT") {
    DATA.proof = b.proof ?? {};
    return send(res, 200, { proof: DATA.proof });
  }
  if (p === "/_admin/photos/search" && req.method === "GET") {
    if (url.searchParams.get("q") === "limit") return send(res, 429, { code: "try_later" });
    // Stub results: the reviewed starter photos (interiors, equipment, details; no people unless asked).
    const people = url.searchParams.get("people") === "1";
    const hits = Object.values(PHOTOS).filter((x) => people || !x.people).slice(0, 18)
      .map((x) => ({ ...x, people: !!x.people, thumb: `${x.url}?w=400&fit=max&auto=format&q=60`, color: "#d8d2c8", alt: PHOTO_ALT[x.id]?.en ?? "" }));
    return send(res, 200, { ok: true, q: url.searchParams.get("q"), en: "stub", results: hits, hidden: 0, total_pages: 1 });
  }
  if (p === "/_admin/photos/use" && req.method === "POST") return send(res, 200, { ok: true, tracked: false });
  if (p === "/_admin/pages" && req.method === "GET") {
    const refs = refsOf();
    const media = state.media.map((m) => ({ ...m, refs: refs.get(m.file) ?? [], usage: (refs.get(m.file) ?? []).filter((r) => r.src === "draft").length }));
    return send(res, 200, { site: state.site, languages: DEFAULT_LANGUAGES, pages: state.pages, data: DATA, page_codes: PAGE_CODES, media, limits: {}, online_booking: { doctors: 4, instant: 1, request: 3 } });
  }
  const m = /^\/_admin\/pages\/([0-9a-f-]{36})$/.exec(p);
  if (m && req.method === "PUT") {
    const pg = state.pages.find((x) => x.id === m[1]);
    if (!pg) return send(res, 404, { code: "not_found" });
    if (b.rev !== pg.rev) return send(res, 409, { code: "version_conflict" });
    const errors = checkPage(b.draft, b.title ?? {}, b.slug);
    if (errors.length) return send(res, 422, { code: "invalid_site", errors });
    Object.assign(pg, { draft: b.draft, rev: pg.rev + 1 }, b.title ? { title: b.title } : {}, typeof b.slug === "string" && pg.slug !== "" ? { slug: b.slug } : {});
    return send(res, 200, { id: pg.id, rev: pg.rev, slug: pg.slug, title: pg.title, draft_at: new Date().toISOString() });
  }
  if (p === "/_admin/pages" && req.method === "POST") {
    if (b.site_rev !== state.site.draft_rev) return send(res, 409, { code: "version_conflict" });
    if (state.pages.some((x) => x.slug === b.slug)) return send(res, 409, { code: "slug_taken" });
    const row = { id: `00000000-0000-4000-8000-${randomBytes(6).toString("hex")}`, slug: b.slug, kind: b.kind, title: b.title, position: state.pages.length, draft: b.draft, rev: 1 };
    state.pages.push(row);
    return send(res, 201, { ...row, site_rev: ++state.site.draft_rev });
  }
  if (m && req.method === "DELETE") {
    state.pages = state.pages.filter((x) => x.id !== m[1]);
    return send(res, 200, { site_rev: ++state.site.draft_rev });
  }
  if (p === "/_admin/pages/order" && req.method === "PUT") {
    state.pages = b.ids.map((id: string) => state.pages.find((x) => x.id === id));
    return send(res, 200, { site_rev: ++state.site.draft_rev });
  }
  if (p === "/_admin/theme" && req.method === "PUT") {
    state.site.theme = b.theme;
    return send(res, 200, { site_rev: ++state.site.draft_rev, theme: b.theme });
  }
  if (p === "/_admin/media/upload-url" && req.method === "POST") {
    const used = mediaBytes() + 2_780_000;
    if (used + Number(b.bytes) > Number(process.env.STORAGE_LIMIT ?? 104857600)) return send(res, 422, { code: "quota" });
    if (b.of) {
      const file = `${String(b.of).slice(0, 32)}-${b.w}.webp`;
      return send(res, 200, { url: `/_admin/media/upload?f=${file}&of=${b.of}`, file, expires_in: 300, max_bytes: b.bytes });
    }
    const file = `${randomBytes(16).toString("hex")}.${MEDIA_EXT[b.type as keyof typeof MEDIA_EXT]}`;
    return send(res, 200, { url: `/_admin/media/upload?f=${file}`, file, expires_in: 300, max_bytes: b.bytes });
  }
  if (p === "/_admin/media/upload" && req.method === "PUT") {
    const img = cleanImage(new Uint8Array(raw));
    if (typeof img === "string") return send(res, 415, { code: img });
    const file = url.searchParams.get("f")!;
    files.set(`/media/${file}`, { type: img.type, body: img.bytes });
    const of = url.searchParams.get("of");
    if (of) {
      const m = state.media.find((x) => x.file === of);
      if (!m) return send(res, 404, { code: "not_found" });
      const w = Number(/-(\d+)\.webp$/.exec(file)![1]);
      m.variants = [...(m.variants ?? []).filter((v: { w: number }) => v.w !== w), { w, file, bytes: img.bytes.length, width: img.width, height: img.height }].sort((a, c) => a.w - c.w);
      m.variant_bytes = m.variants.reduce((a: number, v: { bytes: number }) => a + v.bytes, 0);
      return send(res, 201, { file: of, variants: m.variants });
    }
    const row = { file, url: `/media/${file}`, type: img.type, bytes: img.bytes.length, width: img.width, height: img.height, variants: [], variant_bytes: 0, folder: "", at: new Date().toISOString(), by: "Dr. Magd" };
    state.media.unshift(row);
    return send(res, 201, row);
  }
  if (p === "/_admin/library" && req.method === "GET") {
    return send(res, 200, LIBRARY_ALL.map((e, i) => ({ key: e.key, name: e.name, category: e.category, vertical: e.vertical, section: e.section, tags: e.tags, family: e.family, theme: e.theme,
      // The Worker serves R2 thumbnails; the fixture only when THUMBS_DIR holds them (else the editor draws live ones).
      ...(process.env.THUMBS_DIR && existsSync(join(process.env.THUMBS_DIR, `${e.key}.webp`)) ? { thumb: `/_lib/${e.key}.webp` } : {}), position: i })));
  }
  if (p === "/_admin/storage") {
    const media = mediaBytes();
    const total = media + 2_400_000 + 380_000;
    const limit = Number(process.env.STORAGE_LIMIT ?? 104857600);
    return send(res, 200, { site_media: media, bill_photos: 2_400_000, brand: 380_000, other: 0, total, limit, left: Math.max(0, limit - total), over: total >= limit });
  }
  if (p === "/_admin/blocks" && req.method === "GET") return send(res, 200, state.blocks);
  if (p === "/_admin/blocks" && req.method === "POST") {
    const row = { id: crypto.randomUUID(), name: String(b.name).slice(0, 60), kind: b.kind, node: b.node, updated_at: new Date().toISOString() };
    state.blocks.unshift(row);
    return send(res, 200, row);
  }
  const blk = /^\/_admin\/blocks\/([0-9a-f-]{36})$/.exec(p)?.[1];
  if (blk && req.method === "DELETE") {
    state.blocks = state.blocks.filter((x) => x.id !== blk);
    return send(res, 200, { ok: true });
  }
  const mf = /^\/_admin\/media\/([0-9a-f]{32}\.(?:webp|jpg|png))$/.exec(p)?.[1];
  if (mf && req.method === "PATCH") {
    const m = state.media.find((x) => x.file === mf) as Record<string, unknown> | undefined;
    if (!m) return send(res, 404, { code: "not_found" });
    Object.assign(m, b.alt ? { alt: b.alt } : {}, typeof b.fx === "number" ? { fx: b.fx } : {}, typeof b.fy === "number" ? { fy: b.fy } : {}, typeof b.folder === "string" ? { folder: b.folder } : {});
    return send(res, 200, m);
  }
  if (p === "/_admin/history" && req.method === "GET") {
    const pid = url.searchParams.get("page");
    const pg = state.pages.find((x) => x.id === pid);
    if (!pg) return send(res, 404, { code: "not_found" });
    return send(res, 200, {
      drafts: state.history.filter((h) => h.page === pid).sort((a, c) => c.at.localeCompare(a.at)).map((h) => ({ id: h.id, kind: h.kind, name: h.name, at: h.at, by: "Dr. Magd", bytes: JSON.stringify(h.draft).length })),
      versions: state.versions.slice().reverse().map((v) => ({ number: v.number, at: v.published_at, by: v.by, live: v.number === state.site.live_version,
        has_page: (v.pages as { slug: string }[]).some((x) => x.slug === pg.slug) })),
      live_version: state.site.live_version, state: "live" });
  }
  if (p === "/_admin/history" && req.method === "POST") {
    const pg = state.pages.find((x) => x.id === b.page);
    if (!pg) return send(res, 404, { code: "not_found" });
    const last = state.history.filter((h) => h.page === b.page).sort((a, c) => c.at.localeCompare(a.at))[0];
    if (b.kind === "auto" && last && (JSON.stringify(last.draft) === JSON.stringify(pg.draft) || Date.now() - Date.parse(last.at) < 600_000)) return send(res, 200, { skipped: true });
    const row = { id: crypto.randomUUID(), page: b.page, kind: b.kind, name: b.name || null, at: new Date().toISOString(), draft: structuredClone(pg.draft), title: pg.title };
    state.history.push(row);
    return send(res, 200, { id: row.id, kind: row.kind, name: row.name, at: row.at });
  }
  const hid = /^\/_admin\/history\/([0-9a-f-]{36})$/.exec(p)?.[1];
  if (hid) {
    const h = state.history.find((x) => x.id === hid);
    return h ? send(res, 200, h) : send(res, 404, { code: "not_found" });
  }
  const vn = /^\/_admin\/versions\/(\d+)$/.exec(p)?.[1];
  if (vn) {
    const v = state.versions.find((x) => x.number === Number(vn));
    if (!v) return send(res, 404, { code: "not_found" });
    const list = v.pages as { slug: string; kind: string; title: unknown; draft: Record<string, unknown> }[];
    const e = list.find((x) => x.slug === (url.searchParams.get("slug") ?? ""));
    const home = list.find((x) => x.slug === "");
    return send(res, 200, { number: v.number, at: v.published_at, found: !!e, draft: e?.draft ?? null, title: e?.title ?? null, kind: e?.kind ?? null,
      header: home?.draft.header ?? null, footer: home?.draft.footer ?? null });
  }
  if (p === "/_admin/media/delete" && req.method === "POST") {
    const refs = refsOf();
    const deleted: { file: string; bytes: number }[] = [], refused: { file: string; refs: unknown[] }[] = [];
    for (const f of b.files as string[]) {
      const m = state.media.find((x) => x.file === f);
      if (!m) continue;
      if (refs.get(f)?.length) refused.push({ file: f, refs: refs.get(f)! });
      else {
        deleted.push({ file: f, bytes: m.bytes + (m.variant_bytes ?? 0) });
        state.media = state.media.filter((x) => x.file !== f);
        files.delete(`/media/${f}`);
        for (const v of m.variants ?? []) files.delete(`/media/${v.file}`);
      }
    }
    const media = mediaBytes(), limit = Number(process.env.STORAGE_LIMIT ?? 104857600), total = media + 2_780_000;
    return send(res, 200, { deleted, refused, missing: [], storage: { site_media: media, bill_photos: 2_400_000, brand: 380_000, other: 0, total, limit, left: Math.max(0, limit - total), over: total >= limit } });
  }
  if (p === "/_admin/media/folders") {
    if (req.method === "POST") {
      if (b.op === "create" && !state.folders.some((f) => f.toLowerCase() === String(b.name).toLowerCase())) state.folders.push(b.name);
      if (b.op === "rename") {
        state.folders = state.folders.filter((f) => f.toLowerCase() !== String(b.name).toLowerCase()).concat(b.to);
        for (const m of state.media) if (String(m.folder ?? "").toLowerCase() === String(b.name).toLowerCase()) m.folder = b.to;
      }
      if (b.op === "remove") {
        state.folders = state.folders.filter((f) => f.toLowerCase() !== String(b.name).toLowerCase());
        for (const m of state.media) if (String(m.folder ?? "").toLowerCase() === String(b.name).toLowerCase()) m.folder = "";
      }
    }
    return send(res, 200, folderList());
  }
  if (p === "/_admin/media/move" && req.method === "POST") {
    let n = 0;
    for (const m of state.media) if ((b.files as string[]).includes(m.file)) { m.folder = b.folder; n++; }
    return send(res, 200, { moved: n, folder: b.folder });
  }
  if (p === "/_admin/media/derive" && req.method === "POST") {
    const m = state.media.find((x) => x.file === b.file);
    if (m) m.derived_from = b.from;
    return send(res, 200, { file: b.file, derived_from: b.from });
  }
  // Infra round: the domain panel. DOMAIN=on answers as if Cloudflare for SaaS were enabled (records, check, remove).
  if (p === "/_admin/domain" || p.startsWith("/_admin/domain/")) {
    const g = globalThis as unknown as { __dom?: Record<string, unknown> | null };
    const base = { available: process.env.DOMAIN === "on", ...(process.env.DOMAIN === "on" ? {} : { reason: "saas_not_enabled" }), fallback: "sites.bondxtech.com", subdomain: "elmagd" };
    if (p === "/_admin/domain" && req.method === "POST" && base.available) {
      const host = String(b.host ?? "").toLowerCase();
      g.__dom = { host, alt_host: null, status: "pending", ssl_status: "pending_validation", alt_status: null, redirect_subdomain: true, last_error: null,
        created_at: new Date().toISOString(), checked_at: null, activated_at: null,
        records: [{ type: "CNAME", name: host, value: "sites.bondxtech.com", why: "route" }, { type: "TXT", name: `_cf-custom-hostname.${host}`, value: "1234-abcd", why: "ownership" },
          { type: "TXT", name: `_acme-challenge.${host}`, value: "xyz-123", why: "certificate" }] };
    }
    if (p === "/_admin/domain/check" && g.__dom) g.__dom = { ...g.__dom, status: "active", ssl_status: "active", checked_at: new Date().toISOString() };
    if (p === "/_admin/domain/remove") g.__dom = null;
    if (p === "/_admin/domain" && req.method === "POST" && !base.available) return send(res, 409, { code: "not_available" });
    return send(res, 200, { ...base, domain: g.__dom ?? null });
  }
  if (p === "/_admin/code-check") return process.env.CODE === "off" ? send(res, 403, { code: "custom_code_off" }) : send(res, 200, { ok: true });
  if (p === "/_admin/code-preview" && req.method === "POST") {
    const path = `/_code/p-${randomBytes(4).toString("hex")}.html`;
    state.codes.set(path, codeDoc({ html: b.html, css: b.css, js: b.js }));
    return send(res, 200, { url: path, expires_in: 3600 });
  }
  if (p === "/_admin/ai/quota") return send(res, 200, { quota: state.quota });
  if (p === "/_admin/ai" && req.method === "POST") {
    await new Promise((r) => setTimeout(r, 600));
    state.quota.day_used++; state.quota.month_used++; state.quota.left--;
    const langs = [state.site.default_lang, ...state.site.extra_langs];
    if (b.action === "draft_section") {
      const raw = structuredClone(AI_SECTION);
      if (b.image) raw.section.style = { ...(raw.section.style ?? {}), desktop: { ...(raw.section.style?.desktop ?? {}), bg: { img: b.image, overlay: "black", ov: 45 } } };
      const r = cleanAiSectionV2(raw, langs, b.image ?? null);
      return r.ok ? send(res, 200, { ok: true, section: r.value, notes: r.notes, quota: state.quota }) : send(res, 502, { code: "try_again", quota: state.quota });
    }
    if (b.action === "draft_page" && b.v2) {
      // «ابنيلي صفحة كاملة» stub: a model-like answer built on library designs (ids, texts kept), then the same check.
      const pick = (k: string) => { const x = structuredClone(LIBRARY_ALL.find((e) => e.key === k)!.section) as Record<string, unknown>; return x; };
      const raw = { title: { ar: "عرض تبييض الأسنان", en: "Teeth whitening offer" }, sections: [pick("bold_hero_offer"), pick("bold_services_prices"), pick("bold_doctors_grid"), pick("clinical_services_bento")] };
      if (b.image) (raw.sections[0] as { style: { desktop: Record<string, unknown> } }).style.desktop.bg = { img: b.image, overlay: "black", ov: 45 };
      const r = cleanAiPageV2(raw, langs, b.kind, b.image ?? null);
      return r.ok ? send(res, 200, { ok: true, ...r.value, notes: r.notes, quota: state.quota }) : send(res, 502, { code: "try_again", quota: state.quota });
    }
    if (b.action === "restyle_section") {
      const ids: string[] = [];
      const walk = (n: Node) => { ids.push(n.id); for (const c of n.children ?? []) walk(c); };
      walk(b.section);
      const raw = b.mode === "style"
        ? { section: { tone: "dark" }, styles: { [ids[0]]: { desktop: { pt: 10, pb: 10, bg: { grad: { from: "primary", to: "accent", angle: 135 } }, align: "center" } } } }
        : { phone: Object.fromEntries(ids.map((id, i) => [id, i === 0 ? { pt: 7, pb: 7, align: "center" } : {}])) };
      const r = cleanAiRestyle(raw, b.section, b.mode, langs);
      return r.ok ? send(res, 200, { ok: true, section: r.value, notes: r.notes, quota: state.quota }) : send(res, 502, { code: "try_again", quota: state.quota });
    }
    if (b.action === "draft_page") {
      const r = cleanAiDraft(structuredClone(AI_STUB), langs, b.kind);
      return r.ok ? send(res, 200, { ok: true, ...r.value, notes: r.notes, quota: state.quota }) : send(res, 502, { code: "try_again", quota: state.quota });
    }
    // Rewrite stub: every text of every language map, deep (lists too): improved gets a mark, translate fills `to`.
    const rw = (v: unknown): unknown => {
      if (Array.isArray(v)) return v.map(rw);
      if (v && typeof v === "object") {
        const o = v as Record<string, unknown>;
        if (Object.values(o).every((x) => typeof x === "string") && Object.keys(o).every((k) => /^[a-z]{2}$/.test(k))) {
          if (b.mode === "translate") return { [b.to]: `${o[b.from] ?? ""} (${b.to})` };
          return Object.fromEntries(Object.entries(o).map(([l, x]) => [l, b.mode === "shorten" ? String(x).split(/[.،,]/)[0] : `${x} ✓`]));
        }
        return Object.fromEntries(Object.entries(o).map(([k, x]) => [k, rw(x)]));
      }
      return v;
    };
    const out = rw(b.section.content) as Record<string, unknown>;
    const r = cleanAiSection({ content: out }, b.section, langs, b.mode, b.to);
    return r.ok ? send(res, 200, { ok: true, section: r.value, notes: r.notes, quota: state.quota }) : send(res, 502, { code: "try_again", quota: state.quota });
  }
  if (p === "/_admin/consents" && req.method === "GET") return send(res, 200, { consents: state.consents });
  if (p === "/_admin/consents" && req.method === "POST") {
    const row = { id: crypto.randomUUID(), kind: b.kind, subject_label: String(b.subject_label).slice(0, 40), scope: { what: b.what, how: b.how },
      recorded_at: new Date().toISOString(), recorded_by: "dev", withdrawn_at: null };
    state.consents.unshift(row);
    return send(res, 201, row);
  }
  if (p === "/_admin/editor-session/end") return send(res, 200, { ok: true });
  send(res, 404, { code: "not_found" });
}).listen(PORT, () => console.log(`editor fixture on http://localhost:${PORT}/_editor/`));
