// Autosave of page drafts (every page the editor changed: the open page, and the home page when the site header or
// footer changed). Each draft is checked with validateSite first (errors shown on the node and in the checks list;
// nothing is sent), then saved after a short pause with the page's rev (optimistic check: a 409 opens the conflict
// choice; nothing is overwritten). Theme edits are saved the same way with the site's rev.

import { validateSite } from "../../src/index.ts";
import type { PageDraftV2, SchemaError, Theme } from "../../src/index.ts";
import { ApiError, savePage, saveTheme, historySave } from "./api.ts";
import { toHost } from "./bridge.ts";
import { getState, setOnWorking, setState } from "./state.ts";

let timer: ReturnType<typeof setTimeout> | null = null;
let inflight: Promise<void> | null = null;
const dirty = new Set<string>();

/** Errors of one page's draft, paths relative to the draft (`sections[2].children[0]…`). */
export function draftErrors(pageId: string, draft: PageDraftV2, working = getState().working): SchemaError[] {
  const b = getState().bundle;
  if (!b) return [];
  const idx = b.pages.findIndex((p) => p.id === pageId);
  if (idx < 0) return [];
  // Only this page's draft is checked in full; the others are passed as they are (slugs and titles count).
  const pages = b.pages.map((p, i) => ({ slug: p.slug, kind: p.kind, title: p.title, draft: i === idx ? draft : working[p.id] ?? p.draft }));
  const at = `pages[${idx}].draft.`;
  return validateSite(b.site, pages, b.languages).errors.filter((e) => e.path.startsWith(at))
    .map((e) => ({ path: e.path.slice(at.length), code: e.code }));
}

function check(pageIds: string[]): void {
  const s = getState();
  const errors = { ...s.errors };
  for (const id of pageIds) {
    const d = s.working[id];
    if (d) errors[id] = draftErrors(id, d);
  }
  setState({ errors });
}

setOnWorking((changed) => {
  for (const id of changed) dirty.add(id);
  // Validation is quick but not free: once per pause.
  if (timer) clearTimeout(timer);
  setState({ save: "dirty" });
  timer = setTimeout(() => void flush(), 800);
});

const anyErrors = () => Object.values(getState().errors).reduce((a, e) => a + e.length, 0);

export async function flush(): Promise<void> {
  if (timer) {
    clearTimeout(timer);
    timer = null;
  }
  if (inflight) {
    await inflight;
    if (dirty.size) return flush();
    return;
  }
  if (getState().conflict) return;
  const ids = [...dirty];
  if (!ids.length) return;
  check(ids);
  const s = getState();
  const ok = ids.filter((id) => !(s.errors[id]?.length));
  const bad = ids.filter((id) => s.errors[id]?.length);
  if (!ok.length) {
    setState({ save: "invalid" });
    return;
  }
  setState({ save: "saving" });
  inflight = (async () => {
    for (const id of ok) {
      dirty.delete(id);
      const st = getState();
      const page = st.bundle?.pages.find((p) => p.id === id);
      const draft = st.working[id];
      if (!page || !draft) continue;
      if (st.saved[id] === draft) continue;
      try {
        const r = await savePage(id, { rev: page.rev, draft });
        setState((x) => ({
          saved: { ...x.saved, [id]: draft },
          bundle: x.bundle ? { ...x.bundle, pages: x.bundle.pages.map((p) => (p.id === id ? { ...p, rev: r.rev, draft } : p)) } : x.bundle,
          savedAt: new Date(r.draft_at ?? Date.now()),
        }));
        toHost({ type: "saved", page: id, rev: r.rev, at: r.draft_at });
        // Version history (T304): a snapshot at most every 10 minutes per page (the server decides; quiet if absent).
        historySave(id, "auto").catch(() => null);
      } catch (e) {
        const err = e as ApiError;
        if (err.code === "version_conflict") {
          dirty.add(id);
          setState({ conflict: true, save: "failed" });
          return;
        }
        if (err.code === "invalid_site") {
          setState((x) => ({ errors: { ...x.errors, [id]: err.errors }, save: "invalid" }));
          dirty.add(id);
          continue;
        }
        if (err.status === 401) {
          setState({ ended: true, save: "failed" });
          return;
        }
        dirty.add(id);
        setState({ save: err.code === "offline" ? "offline" : "failed" });
        timer = setTimeout(() => void flush(), 5000);
        return;
      }
    }
  })();
  await inflight;
  inflight = null;
  for (const id of bad) dirty.add(id);
  const left = [...dirty].filter((id) => !(getState().errors[id]?.length));
  if (getState().save === "saving") setState({ save: anyErrors() && bad.length ? "invalid" : "saved" });
  if (left.length && !getState().conflict && !timer) await flush();
}

/** Re-checks pages (after the theme or another page changed something they depend on). */
export function recheck(ids = Object.keys(getState().working)): void {
  check(ids);
}

export const hasUnsaved = () => dirty.size > 0 || !!inflight || ["invalid", "failed", "dirty", "saving", "offline"].includes(getState().save);

// ------------------------------------------------------------------------------------------------ theme
let themeTimer: ReturnType<typeof setTimeout> | null = null;
/** Applies a theme at once (the canvas restyles) and saves it after a pause. */
export function setTheme(theme: Theme): void {
  setState((s) => (s.bundle ? { bundle: { ...s.bundle, site: { ...s.bundle.site, theme } }, themeSave: "saving" } : {}));
  if (themeTimer) clearTimeout(themeTimer);
  themeTimer = setTimeout(async () => {
    const b = getState().bundle;
    if (!b) return;
    try {
      const r = await saveTheme(b.site.draft_rev, b.site.theme);
      setState((s) => (s.bundle ? { bundle: { ...s.bundle, site: { ...s.bundle.site, draft_rev: r.site_rev } }, themeSave: "saved", savedAt: new Date() } : {}));
    } catch (e) {
      const code = (e as ApiError).code;
      setState({ themeSave: code === "palette_locked" ? "locked" : "failed" });
      if (code === "version_conflict") setState({ conflict: true });
    }
  }, 700);
}
