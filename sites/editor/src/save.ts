// Autosave of the open page's DRAFT: validated with validateSite first (errors shown on the fields, nothing sent),
// then saved after a short pause with the page's rev (optimistic check: a 409 opens the conflict choice).

import { validateSite } from "../../src/index.ts";
import type { PageDraft, SchemaError } from "../../src/index.ts";
import { ApiError, savePage } from "./api.ts";
import { toHost } from "./bridge.ts";
import { getState, setState, updatePage } from "./store.ts";

let timer: ReturnType<typeof setTimeout> | null = null;
let inflight: Promise<void> | null = null;
let pending: { pageId: string; draft: PageDraft } | null = null;
/** The last draft typed for each page (kept when it cannot be saved: invalid or in conflict). */
export const typed = new Map<string, PageDraft>();

export function draftErrors(pageId: string, draft: PageDraft): SchemaError[] {
  const b = getState().bundle;
  if (!b) return [];
  const idx = b.pages.findIndex((p) => p.id === pageId);
  if (idx < 0) return [];
  const pages = b.pages.map((p, i) => ({ slug: p.slug, kind: p.kind, title: p.title, draft: i === idx ? draft : p.draft }));
  const at = `pages[${idx}].draft.`;
  return validateSite(b.site, pages, b.languages).errors.filter((e) => e.path.startsWith(at))
    .map((e) => ({ path: e.path.slice(at.length), code: e.code }));
}

export function draftChanged(pageId: string, draft: PageDraft): void {
  const page = getState().bundle?.pages.find((p) => p.id === pageId);
  if (!page) return;
  typed.set(pageId, draft);
  const same = JSON.stringify(page.draft) === JSON.stringify(draft);
  const errors = draftErrors(pageId, draft);
  if (errors.length) {
    pending = null;
    if (timer) clearTimeout(timer);
    setState({ errors, save: "invalid" });
    return;
  }
  setState({ errors: [] });
  if (same && !pending) {
    if (getState().save !== "saving") setState({ save: "saved" });
    return;
  }
  pending = { pageId, draft };
  setState({ save: "dirty" });
  if (timer) clearTimeout(timer);
  timer = setTimeout(() => void flush(), 900);
}

export async function flush(): Promise<void> {
  if (timer) {
    clearTimeout(timer);
    timer = null;
  }
  if (inflight) {
    await inflight;
    if (pending) return flush();
    return;
  }
  const job = pending;
  if (!job || getState().conflict) return;
  pending = null;
  const page = getState().bundle?.pages.find((p) => p.id === job.pageId);
  if (!page) return;
  setState({ save: "saving" });
  inflight = (async () => {
    try {
      const r = await savePage(job.pageId, { rev: page.rev, draft: job.draft });
      updatePage(job.pageId, { rev: r.rev, draft: job.draft });
      if (!pending) setState({ save: "saved" });
      toHost({ type: "saved", page: job.pageId, rev: r.rev, at: r.draft_at });
    } catch (e) {
      const err = e as ApiError;
      if (err.code === "version_conflict") setState({ conflict: true, save: "failed" });
      else if (err.code === "invalid_site") setState({ errors: err.errors, save: "invalid" });
      else if (err.status === 401) setState({ ended: true, save: "failed" });
      else {
        setState({ save: "failed" });
        if (!pending) pending = job;
        timer = setTimeout(() => void flush(), 5000);
      }
    }
  })();
  await inflight;
  inflight = null;
  if (pending && !getState().conflict) await flush();
}

export const hasUnsaved = () => !!pending || !!inflight || getState().save === "invalid" || getState().save === "failed";
