// Editor state outside React (read with useSyncExternalStore): the loaded site, the open page, the text language,
// the save state and the current validation errors.

import { useSyncExternalStore } from "react";
import type { SchemaError } from "../../src/index.ts";
import type { Bundle, ConsentRow, MediaRow, PageRow } from "./api.ts";
import type { UiLang } from "./i18n.ts";

export type SaveState = "saved" | "saving" | "failed" | "invalid" | "dirty";

export interface State {
  bundle: Bundle | null;
  pageId: string | null;
  lang: string;
  ui: UiLang;
  save: SaveState;
  /** Errors of the open page's draft, paths relative to the draft (`sections[2].content.title.ar`). */
  errors: SchemaError[];
  conflict: boolean;
  previewOpen: boolean;
  dialog: null | "pages" | "theme" | "ai_page" | "ai_section";
  notice: string | null;
  ended: boolean;
  /** Bumped to remount the canvas with fresh data (reload after a conflict). */
  reloadKey: number;
  /** The site's recorded consents (loaded when a before / after pair is edited). */
  consents: ConsentRow[] | null;
}

let state: State = {
  bundle: null, pageId: null, lang: "ar", ui: "ar", save: "saved", errors: [], conflict: false, previewOpen: false,
  dialog: null, notice: null, ended: false, reloadKey: 0, consents: null,
};
const subs = new Set<() => void>();

export const getState = () => state;
export function setState(p: Partial<State> | ((s: State) => Partial<State>)): void {
  state = { ...state, ...(typeof p === "function" ? p(state) : p) };
  for (const f of subs) f();
}
export function useStore<T>(sel: (s: State) => T): T {
  return useSyncExternalStore((cb) => {
    subs.add(cb);
    return () => subs.delete(cb);
  }, () => sel(state));
}

export function currentPage(s = state): PageRow | null {
  return s.bundle?.pages.find((p) => p.id === s.pageId) ?? null;
}

export function updatePage(id: string, patch: Partial<PageRow>): void {
  setState((s) => s.bundle ? { bundle: { ...s.bundle, pages: s.bundle.pages.map((p) => (p.id === id ? { ...p, ...patch } : p)) } } : {});
}

export function addMedia(m: MediaRow): void {
  setState((s) => s.bundle ? { bundle: { ...s.bundle, media: [m, ...s.bundle.media] } } : {});
}
