// Local fixture server for the editor (no database, no Cloudflare): `node editor/dev.ts` after `npm run build`, then
// open http://localhost:8787/_editor/. Serves the built editor with the production CSP and answers the /_admin/*
// routes from memory with the fake Elmagd-like clinic (test/fixtures/elmagd.ts). Used for the screenshots.

import { createServer } from "node:http";
import { randomBytes } from "node:crypto";
import { DEFAULT_LANGUAGES } from "../src/index.ts";
import { DATA, PAGE_CODES, siteFor } from "../test/fixtures/elmagd.ts";
import { EDITOR_CSS, EDITOR_HTML, EDITOR_JS } from "./dist/assets.ts";
import { checkPage, EDITOR_CSP } from "../worker/editor_routes.ts";
import { cleanImage, MEDIA_EXT } from "../worker/media.ts";

const PORT = Number(process.env.PORT ?? 8787);
const { site, pages } = siteFor(process.env.TEMPLATE ?? "dental");
const state = {
  site: { id: "fixture", subdomain: site.subdomain, root_domain: "bondxtech.com", default_lang: site.default_lang,
    extra_langs: site.extra_langs, theme: site.theme ?? {}, settings: site.settings ?? {}, state: "live", live_version: 3, draft_rev: 1 },
  pages: pages.map((p, i) => ({ id: `00000000-0000-4000-8000-00000000000${i}`, slug: p.slug, kind: p.kind, title: p.title, position: i, draft: p.draft, rev: 1 })),
  media: [] as { file: string; url: string; type: string; bytes: number; width: number; height: number }[],
  consents: [] as Record<string, unknown>[],
};
const files = new Map<string, { type: string; body: Uint8Array }>();

const send = (res: import("node:http").ServerResponse, status: number, body: unknown, type = "application/json", extra: Record<string, string> = {}) => {
  res.writeHead(status, { "content-type": type, "cache-control": "no-store", ...extra });
  res.end(typeof body === "string" || body instanceof Uint8Array ? body : JSON.stringify(body));
};

createServer(async (req, res) => {
  const url = new URL(req.url ?? "/", `http://localhost:${PORT}`);
  const p = url.pathname;
  const chunks: Buffer[] = [];
  for await (const c of req) chunks.push(c as Buffer);
  const raw = Buffer.concat(chunks);
  const b = raw.length && (req.headers["content-type"] ?? "").startsWith("application/json") ? JSON.parse(raw.toString()) : {};
  if (p === "/_editor/") return send(res, 200, EDITOR_HTML.replace("__CSRF__", "dev"), "text/html; charset=utf-8", { "content-security-policy": EDITOR_CSP });
  if (p === "/_editor/assets/editor.js") return send(res, 200, EDITOR_JS, "text/javascript");
  if (p === "/_editor/assets/editor.css") return send(res, 200, EDITOR_CSS, "text/css");
  if (p.startsWith("/media/") && files.has(p)) return send(res, 200, files.get(p)!.body, files.get(p)!.type);
  if (p.startsWith("/_admin/") && req.headers["x-csrf"] !== "dev") return send(res, 403, { code: "csrf" });
  if (p === "/_admin/pages" && req.method === "GET") {
    return send(res, 200, { site: state.site, languages: DEFAULT_LANGUAGES, pages: state.pages, data: DATA, page_codes: PAGE_CODES, media: state.media, limits: {}, online_booking: { doctors: 4, instant: 1, request: 3 } });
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
    const file = `${randomBytes(16).toString("hex")}.${MEDIA_EXT[b.type as keyof typeof MEDIA_EXT]}`;
    return send(res, 200, { url: `/_admin/media/upload?f=${file}`, file, expires_in: 300, max_bytes: b.bytes });
  }
  if (p === "/_admin/media/upload" && req.method === "PUT") {
    const img = cleanImage(new Uint8Array(raw));
    if (typeof img === "string") return send(res, 415, { code: img });
    const file = url.searchParams.get("f")!;
    files.set(`/media/${file}`, { type: img.type, body: img.bytes });
    const row = { file, url: `/media/${file}`, type: img.type, bytes: img.bytes.length, width: img.width, height: img.height };
    state.media.unshift(row);
    return send(res, 201, row);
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
