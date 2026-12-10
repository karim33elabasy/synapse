// Calls to the Worker's editor routes (same origin; the session cookie is HttpOnly; `x-csrf` from the page's meta).

import type { I18n, Language, Node, PageDraft, PageDraftV2, SchemaError, Section, SiteData, Stock, Proof, Theme } from "../../src/index.ts";

export interface PageRow {
  id: string;
  slug: string;
  kind: "home" | "page" | "landing";
  title: I18n;
  position: number;
  draft: PageDraft | PageDraftV2;
  rev: number;
}
export interface MediaRow {
  file: string;
  url: string;
  type: string;
  bytes: number;
  width: number;
  height: number;
  /** spec 025 media metadata (absent on older databases). */
  alt?: I18n;
  fx?: number;
  fy?: number;
  folder?: string;
  /** Pages whose draft uses the file (server count at load). */
  usage?: number;
  at?: string;
  /** Phase C: size variants (480 / 960 / 1600 px WebP), every use (drafts, rollback versions, theme, blocks). */
  variants?: { w: number; file: string; bytes: number; width: number; height: number }[];
  variant_bytes?: number;
  refs?: MediaRef[];
  derived_from?: string | null;
  by?: string | null;
}
export interface MediaRef { src: "draft" | "version" | "theme" | "block"; ref: string; label: string }
export interface Bundle {
  site: { id: string; subdomain: string; root_domain: string; default_lang: string; extra_langs: string[]; theme: Theme;
    settings: Record<string, unknown>; state: string; live_version: number | null; draft_rev: number };
  languages: Language[];
  pages: PageRow[];
  data: SiteData;
  page_codes: Record<string, string>;
  media: MediaRow[];
  limits: Record<string, number>;
  /** Doctors offered online (effective mode not off); absent on older databases. */
  online_booking?: { doctors: number; instant: number; request: number };
}

export class ApiError extends Error {
  constructor(public status: number, public code: string, public errors: SchemaError[] = []) {
    super(code);
  }
}

const csrf = () => document.querySelector<HTMLMetaElement>('meta[name="synapse-csrf"]')?.content ?? "";

export async function api<T>(method: string, path: string, body?: unknown, raw?: Blob): Promise<T> {
  const headers: Record<string, string> = { "x-csrf": csrf() };
  if (body !== undefined) headers["content-type"] = "application/json";
  if (raw) headers["content-type"] = raw.type;
  let r: Response;
  try {
    r = await fetch(path, {
      method,
      headers,
      body: raw ?? (body !== undefined ? JSON.stringify(body) : undefined),
      credentials: "same-origin",
      cache: "no-store",
    });
  } catch {
    throw new ApiError(0, "offline");
  }
  const data = await r.json().catch(() => ({}));
  if (!r.ok) throw new ApiError(r.status, (data as { code?: string }).code ?? "error", (data as { errors?: SchemaError[] }).errors ?? []);
  return data as T;
}

export const load = () => api<Bundle>("GET", "/_admin/pages");
export const savePage = (id: string, b: { rev: number; draft: PageDraft | PageDraftV2; title?: I18n; slug?: string }) =>
  api<{ id: string; rev: number; slug: string; title: I18n; draft_at: string }>("PUT", `/_admin/pages/${id}`, b);
export const addPage = (b: { site_rev: number; kind: string; slug: string; title: I18n; draft?: PageDraft | PageDraftV2 }) =>
  api<PageRow & { site_rev: number }>("POST", "/_admin/pages", b);
export const deletePage = (id: string, siteRev: number) => api<{ site_rev: number }>("DELETE", `/_admin/pages/${id}?site_rev=${siteRev}`);
export const orderPages = (siteRev: number, ids: string[]) => api<{ site_rev: number }>("PUT", "/_admin/pages/order", { site_rev: siteRev, ids });
export const saveTheme = (siteRev: number, theme: Theme) => api<{ site_rev: number; theme: Theme }>("PUT", "/_admin/theme", { site_rev: siteRev, theme });
/** A recorded consent of the site (`site_consents`): who (first name / initials), what, how, when, by whom. */
export interface ConsentRow {
  id: string;
  kind: "testimonial" | "before_after" | "photo";
  subject_label: string;
  scope: { what?: string; how?: string };
  recorded_at: string;
  recorded_by: string | null;
  withdrawn_at: string | null;
}
export const listConsents = () => api<{ consents: ConsentRow[] }>("GET", "/_admin/consents");
export const addConsent = (b: { kind: string; subject_label: string; what: string; how: string }) =>
  api<ConsentRow>("POST", "/_admin/consents", b);
/** The clinic's AI allowance (US7). */
export interface AiQuota { day_used: number; day_max: number; month_used: number; month_max: number; left: number }
export interface AiNote { path: string; code: string }
export const aiQuota = () => api<{ quota: AiQuota }>("GET", "/_admin/ai/quota");
export const aiDraft = (b: { kind: "page" | "landing"; prompt: string }) =>
  api<{ ok: true; title: I18n; draft: PageDraft; notes: AiNote[]; quota: AiQuota }>("POST", "/_admin/ai", { action: "draft_page", ...b });
export const aiRewrite = (b: { mode: "improve" | "shorten" | "translate"; from?: string; to?: string; section: Section }) =>
  api<{ ok: true; section: Section; notes: AiNote[]; quota: AiQuota }>("POST", "/_admin/ai", { action: "rewrite_section", ...b });
/** «ابنيلي سكشن» (spec 025): one v2 section from the owner's words and, optionally, one of the site's pictures. */
export const aiSection = (b: { prompt: string; image?: string }) =>
  api<{ ok: true; section: Node; notes: AiNote[]; quota: AiQuota }>("POST", "/_admin/ai", { action: "draft_section", ...b });
// spec 025 editor routes: saved blocks, the platform's section library, media details, storage, custom code preview.
export interface BlockRow { id: string; name: string; kind: "section" | "row"; node: Node; updated_at: string }
export const listBlocks = () => api<BlockRow[]>("GET", "/_admin/blocks");
export const saveBlock = (b: { id?: string; name: string; kind: "section" | "row"; node: Node }) =>
  api<{ id: string; name: string; kind: string; updated_at: string }>("POST", "/_admin/blocks", b);
export const deleteBlock = (id: string) => api<{ ok: boolean }>("DELETE", `/_admin/blocks/${id}`);
export interface LibraryRow { key: string; name: I18n; category: string; vertical: string | null; section: Node; tags?: string[]; thumb?: string; family?: string; theme?: string }
export const listLibrary = () => api<LibraryRow[]>("GET", "/_admin/library");
export interface StorageUsage { site_media: number; bill_photos: number; brand: number; other: number; total: number; limit: number; left: number; over: boolean }
export const storageUsage = () => api<StorageUsage>("GET", "/_admin/storage");
export const updateMedia = (file: string, b: { alt?: I18n; fx?: number; fy?: number; folder?: string }) =>
  api<Record<string, unknown>>("PATCH", `/_admin/media/${file}`, b);
export const listMedia = () => api<MediaRow[]>("GET", "/_admin/media");
export const codePreview = (b: { html?: string; css?: string; js?: string }) =>
  api<{ url: string; expires_in: number }>("POST", "/_admin/code-preview", b);
export const endSession = () => api<{ ok: boolean }>("POST", "/_admin/editor-session/end", {});
export async function uploadImage(blob: Blob): Promise<MediaRow> {
  const g = await api<{ url: string }>("POST", "/_admin/media/upload-url", { type: blob.type, bytes: blob.size });
  return api<MediaRow>("PUT", g.url, undefined, blob);
}
/** A size variant of a stored picture (WebP, `w` = 480 / 960 / 1600). */
export async function uploadVariant(of: string, w: number, blob: Blob): Promise<{ file: string; variants: MediaRow["variants"] }> {
  const g = await api<{ url: string }>("POST", "/_admin/media/upload-url", { type: blob.type, bytes: blob.size, of, w });
  return api("PUT", g.url, undefined, blob);
}
export interface MediaDeleteResult {
  deleted: { file: string; bytes: number }[];
  refused: { file: string; refs: MediaRef[] }[];
  missing: string[];
  storage: StorageUsage;
}
export const deleteMedia = (files: string[]) => api<MediaDeleteResult>("POST", "/_admin/media/delete", { files });
export interface FolderRow { name: string; count: number }
export const listFolders = () => api<FolderRow[]>("GET", "/_admin/media/folders");
export const folderOp = (op: "create" | "rename" | "remove", name: string, to = "") => api<FolderRow[]>("POST", "/_admin/media/folders", { op, name, to });
export const moveMedia = (files: string[], folder: string) => api<{ moved: number; folder: string }>("POST", "/_admin/media/move", { files, folder });
export const deriveMedia = (file: string, from: string) => api<{ file: string; derived_from: string }>("POST", "/_admin/media/derive", { file, from });
export const codeCheck = () => api<{ ok: boolean }>("GET", "/_admin/code-check");

// Version history (spec 025 T304).
export interface HistoryList {
  drafts: { id: string; kind: "auto" | "checkpoint"; name: string | null; at: string; by: string | null; bytes: number }[];
  versions: { number: number; at: string; by: string | null; live: boolean; has_page: boolean }[];
  live_version: number | null;
  state: string;
}
export const historyList = (page: string) => api<HistoryList>("GET", `/_admin/history?page=${page}`);
export const historySave = (page: string, kind: "auto" | "checkpoint", name = "") => api<{ id?: string; skipped?: boolean }>("POST", "/_admin/history", { page, kind, name });
export const historyGet = (id: string) => api<{ id: string; kind: string; name: string | null; at: string; draft: unknown; title: I18n }>("GET", `/_admin/history/${id}`);
export const versionPage = (n: number, slug: string) =>
  api<{ number: number; found: boolean; draft: unknown; title: I18n | null; kind: string | null; header: unknown; footer: unknown }>("GET", `/_admin/versions/${n}?slug=${encodeURIComponent(slug)}`);

// spec 025 Phase C AI: a whole page from one brief (v2 sections), restyle / phone version of a section (styles only).
export const aiPageV2 = (b: { kind: "page" | "landing" | "home"; prompt: string; image?: string }) =>
  api<{ ok: true; title: I18n; draft: PageDraftV2; notes: AiNote[]; quota: AiQuota }>("POST", "/_admin/ai", { action: "draft_page", v2: true, ...b });
export const aiRestyle = (b: { mode: "style" | "mobile"; prompt: string; section: Node }) =>
  api<{ ok: true; section: Node; notes: AiNote[]; quota: AiQuota }>("POST", "/_admin/ai", { action: "restyle_section", ...b });

// Spec 026 gaps: the doctors' website profiles, the clinic's proof data and the photo search (Unsplash via the Worker).
export interface DoctorProfile {
  photo?: string | null; stock?: Stock | null; fx?: number; fy?: number; title?: I18n; creds?: I18n[]; langs?: string[]; bio?: I18n;
  featured?: boolean; sort?: number; since?: number | null;
}
export interface ProfileRow { id: string; name: I18n; title_app?: I18n | null; shown_online?: boolean; profile: DoctorProfile | null }
export const listProfiles = () => api<{ doctors: ProfileRow[] }>("GET", "/_admin/profiles");
export const saveProfile = (doctor: string, profile: DoctorProfile) => api<{ profile: DoctorProfile }>("PUT", `/_admin/profiles/${doctor}`, { profile });
export const getProof = () => api<{ proof: Proof; branches: { id: string; name: I18n }[] }>("GET", "/_admin/proof");
export const saveProof = (proof: Proof) => api<{ proof: Proof }>("PUT", "/_admin/proof", { proof });
export interface PhotoHit extends Stock { thumb: string; color: string | null; alt: string }
export const searchPhotos = (q: string, o: { orientation?: string; page?: number; people?: boolean } = {}) =>
  api<{ ok: true; results: PhotoHit[]; hidden: number; total_pages: number; en: string }>("GET",
    `/_admin/photos/search?q=${encodeURIComponent(q)}${o.orientation ? `&orientation=${o.orientation}` : ""}&page=${o.page ?? 1}${o.people ? "&people=1" : ""}`);
/** Infra round: the site's own domain (Cloudflare for SaaS), through the Worker to the Edge Function site-domain. */
export interface DomainRecord { type: "CNAME" | "TXT"; name: string; value: string; why: "route" | "ownership" | "certificate" }
export interface DomainRow {
  host: string; alt_host: string | null; status: "pending" | "active" | "failed" | "unavailable"; ssl_status: string | null; alt_status: string | null;
  records: DomainRecord[]; redirect_subdomain: boolean; last_error: string | null; created_at: string; checked_at: string | null; activated_at: string | null;
}
export interface DomainState { available: boolean; reason?: string; fallback: string; subdomain: string; domain: DomainRow | null }
export const domainStatus = () => api<DomainState>("GET", "/_admin/domain");
export const domainAdd = (host: string, alt: boolean) => api<DomainState>("POST", "/_admin/domain", { host, alt });
export const domainCheck = () => api<DomainState>("POST", "/_admin/domain/check", {});
export const domainRemove = () => api<DomainState>("POST", "/_admin/domain/remove", {});
export const domainSettings = (redirect_subdomain: boolean) => api<DomainState>("POST", "/_admin/domain/settings", { redirect_subdomain });
export const usePhoto =(id: string) => api<{ ok: boolean }>("POST", "/_admin/photos/use", { id });
