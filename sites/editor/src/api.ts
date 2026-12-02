// Calls to the Worker's editor routes (same origin; the session cookie is HttpOnly; `x-csrf` from the page's meta).

import type { I18n, Language, PageDraft, SchemaError, SiteData, Theme } from "../../src/index.ts";

export interface PageRow {
  id: string;
  slug: string;
  kind: "home" | "page" | "landing";
  title: I18n;
  position: number;
  draft: PageDraft;
  rev: number;
}
export interface MediaRow {
  file: string;
  url: string;
  type: string;
  bytes: number;
  width: number;
  height: number;
}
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
export const savePage = (id: string, b: { rev: number; draft: PageDraft; title?: I18n; slug?: string }) =>
  api<{ id: string; rev: number; slug: string; title: I18n; draft_at: string }>("PUT", `/_admin/pages/${id}`, b);
export const addPage = (b: { site_rev: number; kind: string; slug: string; title: I18n; draft?: PageDraft }) =>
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
export const aiRewrite = (b: { mode: "improve" | "shorten" | "translate"; from?: string; to?: string; section: unknown }) =>
  api<{ ok: true; section: import("../../src/index.ts").Section; notes: AiNote[]; quota: AiQuota }>("POST", "/_admin/ai", { action: "rewrite_section", ...b });
/** «ابنيلي سكشن» (spec 025): one v2 section from the owner's words and, optionally, one of the site's pictures. */
export const aiSection = (b: { prompt: string; image?: string }) =>
  api<{ ok: true; section: import("../../src/index.ts").Node; notes: AiNote[]; quota: AiQuota }>("POST", "/_admin/ai", { action: "draft_section", ...b });
export const endSession = () => api<{ ok: boolean }>("POST", "/_admin/editor-session/end", {});
export async function uploadImage(blob: Blob): Promise<MediaRow> {
  const g = await api<{ url: string }>("POST", "/_admin/media/upload-url", { type: blob.type, bytes: blob.size });
  return api<MediaRow>("PUT", g.url, undefined, blob);
}
