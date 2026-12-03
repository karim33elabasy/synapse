// Editor state outside React (read with useSyncExternalStore): the loaded site, every page's working draft (v2),
// selection, device, panels, history (undo / redo), clipboard and notices. Edits go through `edit()`, which records
// history and schedules the autosave of the pages it touched (the open page; the home page when the site header or
// footer changed).

import { useSyncExternalStore } from "react";
import { BP_DEVICE, isV2, upgradePages } from "../../src/index.ts";
import type { Bp, Node, PageDraftV2, SchemaError, Stock } from "../../src/index.ts";
import type { AiQuota, BlockRow, Bundle, LibraryRow, MediaRow, PageRow, StorageUsage } from "./api.ts";
import type { UiLang } from "./i18n.ts";
import { STRINGS } from "./i18n.ts";
import type { Forest } from "./tree.ts";
import { find, forestIds, reMint } from "./tree.ts";

export type SaveState = "saved" | "saving" | "failed" | "invalid" | "dirty" | "offline";
export type Tab = "build" | "pages" | "theme" | "clinic" | "settings";
export type LeftView = "palette" | "library" | "blocks" | "layers";
export type Dialog = null | "media" | "ai" | "preview" | "templates" | "block" | "shortcuts" | "history" | "help";

export interface Toast { text: string; kind: "info" | "ok" | "warn"; at: number; action?: { label: string; run: () => void } }

export interface State {
  bundle: Bundle | null;
  pageId: string | null;
  /** Every page's draft as the editor holds it (v2). */
  working: Record<string, PageDraftV2>;
  /** What the server holds for each page (last load or save). */
  saved: Record<string, PageDraftV2>;
  lang: string;
  ui: UiLang;
  tab: Tab;
  left: LeftView;
  palette: "build" | "clinic";
  device: Bp;
  /** A custom canvas width (drag to resize); null = the device's width. */
  width: number | null;
  selected: string[];
  editing: string | null;
  save: SaveState;
  savedAt: Date | null;
  /** Validation errors of each page, paths relative to the draft. */
  errors: Record<string, SchemaError[]>;
  conflict: boolean;
  dialog: Dialog;
  /** What the media dialog picks for (a callback receives the chosen picture). */
  mediaPick: ((m: MediaRow) => void) | null;
  /** Spec 026 gaps: where a starter photo from «صور جاهزة» goes (null: the slot takes only the clinic's pictures). */
  stockPick: ((s: Stock) => void) | null;
  aiTarget: { index: number } | null;
  /** Which form the AI dialog opens with (Phase C: one section or a whole page). */
  aiMode?: "section" | "page";
  toast: Toast | null;
  ended: boolean;
  notice: string | null;
  quota: AiQuota | null;
  storage: StorageUsage | null;
  library: LibraryRow[] | null;
  blocks: BlockRow[] | null;
  /** Theme edits wait for the save; locked by the platform. */
  themeSave: "saved" | "saving" | "failed" | "locked";
  /** Uploads in progress, by node id (placeholder text on the canvas). */
  uploading: Record<string, boolean>;
  /** Consents of the site (loaded when a before / after pair is edited). */
  consents: import("./api.ts").ConsentRow[] | null;
  history: { past: number; future: number };
  /** The editor's own confirm / prompt (ask.tsx) waiting for an answer. */
  ask: import("./ask.tsx").Ask | null;
  /** The pre-publish panel is open (PublishCheck.tsx). */
  prepub: boolean;
}

let state: State = {
  bundle: null, pageId: null, working: {}, saved: {}, lang: "ar", ui: "ar", tab: "build", left: "palette", palette: "build",
  device: "desktop", width: null, selected: [], editing: null, save: "saved", savedAt: null, errors: {}, conflict: false,
  dialog: null, mediaPick: null, stockPick: null, aiTarget: null, toast: null, ended: false, notice: null, quota: null, storage: null, library: null,
  blocks: null, themeSave: "saved", uploading: {}, consents: null, history: { past: 0, future: 0 },
  ask: null,
  prepub: false,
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
export const useT = () => STRINGS[useStore((s) => s.ui)];
export const T = () => STRINGS[state.ui];

// ------------------------------------------------------------------------------------------------ pages
export function currentPage(s = state): PageRow | null {
  return s.bundle?.pages.find((p) => p.id === s.pageId) ?? null;
}
export function homePage(s = state): PageRow | null {
  return s.bundle?.pages.find((p) => p.slug === "") ?? null;
}
export const deviceWidth = (s = state) => s.width ?? BP_DEVICE[s.device];

/** Every page as v2 (v1 drafts upgraded with the site's other pages, as the renderer does). */
export function upgradeAll(b: Bundle): Record<string, PageDraftV2> {
  const style = (b.site.theme as { style?: string } | undefined)?.style;
  const up = upgradePages(b.pages.map((p) => ({ id: p.id, slug: p.slug, kind: p.kind, draft: p.draft })), style);
  const out: Record<string, PageDraftV2> = {};
  for (const p of up) out[p.id] = isV2(p.draft) ? p.draft : (p.draft as PageDraftV2);
  return out;
}

export function loadBundle(b: Bundle, pageId: string | null): void {
  const working = upgradeAll(b);
  // A page saved as v1 is "changed" until saved as v2: the first autosave stores the upgraded tree.
  const saved: Record<string, PageDraftV2> = {};
  for (const p of b.pages) saved[p.id] = isV2(p.draft) ? working[p.id] : (p.draft as unknown as PageDraftV2);
  setState({ bundle: b, pageId, working, saved, lang: state.lang && b.languages.some((l) => l.code === state.lang) ? state.lang : b.site.default_lang,
    selected: [], editing: null, errors: {}, conflict: false });
  past.length = 0;
  future.length = 0;
  syncHistory();
}

// ------------------------------------------------------------------------------------------------ forest of the open page
export function forestOf(s = state, pageId = s.pageId): Forest {
  const home = homePage(s);
  const d = pageId ? s.working[pageId] : undefined;
  const h = home ? s.working[home.id] : undefined;
  const f: Forest = { sections: d?.sections ?? [] };
  if (h?.header) f.header = h.header;
  if (h?.footer) f.footer = h.footer;
  return f;
}

/** Writes a forest back into the working drafts: sections to the page, header / footer to the home page. */
function writeForest(s: State, f: Forest, pageId: string): Record<string, PageDraftV2> {
  const working = { ...s.working };
  const page = working[pageId] ?? { schema: 2, sections: [] };
  working[pageId] = page.sections === f.sections ? page : { ...page, sections: f.sections };
  const home = homePage(s);
  if (home) {
    const h = working[home.id] ?? { schema: 2, sections: [] };
    if (h.header !== f.header || h.footer !== f.footer) {
      const next: PageDraftV2 = { ...h };
      if (f.header) next.header = f.header;
      else delete next.header;
      if (f.footer) next.footer = f.footer;
      else delete next.footer;
      working[home.id] = next;
    }
  }
  return working;
}

// ------------------------------------------------------------------------------------------------ history
interface Snap { working: Record<string, PageDraftV2>; pageId: string | null; selected: string[]; key?: string; at: number }
const past: Snap[] = [];
const future: Snap[] = [];
const MAX_HISTORY = 120;
function syncHistory() {
  setState({ history: { past: past.length, future: future.length } });
}

/** Called after every change of `working` (autosave is wired in save.ts). */
let onWorking: (changed: string[]) => void = () => {};
export function setOnWorking(fn: (changed: string[]) => void) {
  onWorking = fn;
}

function changedPages(a: Record<string, PageDraftV2>, b: Record<string, PageDraftV2>): string[] {
  return [...new Set([...Object.keys(a), ...Object.keys(b)])].filter((k) => a[k] !== b[k]);
}

/**
 * One edit of the open page's forest. `key` coalesces quick edits of the same thing (typing in a field) into one
 * history step; `select` sets the selection after the edit.
 */
export function edit(fn: (f: Forest) => Forest | { forest: Forest; select: string | null }, o: { key?: string; select?: string[] | null } = {}): boolean {
  const s = state;
  if (!s.pageId) return false;
  const before = forestOf(s);
  const r = fn(before);
  const f = "forest" in r ? r.forest : r;
  const sel = "forest" in r && r.select ? [r.select] : o.select ?? null;
  if (f === before || (f.sections === before.sections && f.header === before.header && f.footer === before.footer)) {
    if (sel) setState({ selected: sel });
    return false;
  }
  const working = writeForest(s, f, s.pageId);
  const now = Date.now();
  const last = past[past.length - 1];
  if (!(o.key && last && last.key === o.key && now - last.at < 1200 && last.pageId === s.pageId)) {
    past.push({ working: s.working, pageId: s.pageId, selected: s.selected, key: o.key, at: now });
    if (past.length > MAX_HISTORY) past.shift();
  } else last.at = now;
  future.length = 0;
  const changed = changedPages(s.working, working);
  setState({ working, ...(sel ? { selected: sel.filter((id) => !!find(f, id)) } : {}) });
  syncHistory();
  onWorking(changed);
  return true;
}

/** Replaces one page's whole draft (page settings, templates) with history. */
export function editDraft(pageId: string, fn: (d: PageDraftV2) => PageDraftV2, key?: string): void {
  const s = state;
  const d = s.working[pageId];
  if (!d) return;
  const next = fn(d);
  if (next === d) return;
  const now = Date.now();
  const last = past[past.length - 1];
  if (!(key && last && last.key === key && now - last.at < 1200)) {
    past.push({ working: s.working, pageId: s.pageId, selected: s.selected, key, at: now });
    if (past.length > MAX_HISTORY) past.shift();
  } else last.at = now;
  future.length = 0;
  setState({ working: { ...s.working, [pageId]: next } });
  syncHistory();
  onWorking([pageId]);
}

function restore(from: Snap[], to: Snap[]): void {
  const snap = from.pop();
  if (!snap) return;
  const s = state;
  to.push({ working: s.working, pageId: s.pageId, selected: s.selected, at: Date.now() });
  const changed = changedPages(s.working, snap.working);
  const pageId = snap.pageId && s.bundle?.pages.some((p) => p.id === snap.pageId) ? snap.pageId : s.pageId;
  setState({ working: snap.working, pageId, selected: snap.selected, editing: null });
  syncHistory();
  onWorking(changed);
}
export const undo = () => restore(past, future);
export const redo = () => restore(future, past);

// ------------------------------------------------------------------------------------------------ selection
export function select(id: string | null, add = false): void {
  if (!id) return setState({ selected: [], editing: null });
  const s = state;
  if (add) {
    const has = s.selected.includes(id);
    setState({ selected: has ? s.selected.filter((x) => x !== id) : [...s.selected, id], editing: null });
  } else if (s.selected.length !== 1 || s.selected[0] !== id) setState({ selected: [id], editing: s.editing === id ? id : null });
}
export const selectedNode = (s = state): Node | null => (s.selected.length ? find(forestOf(s), s.selected[0])?.node ?? null : null);

// ------------------------------------------------------------------------------------------------ toast
let toastTimer: ReturnType<typeof setTimeout> | null = null;
export function toast(text: string, kind: Toast["kind"] = "info", action?: Toast["action"]): void {
  setState({ toast: { text, kind, at: Date.now(), action } });
  if (toastTimer) clearTimeout(toastTimer);
  // A toast with an action (undo) stays long enough to reach it.
  toastTimer = setTimeout(() => setState({ toast: null }), action ? 9000 : kind === "warn" ? 5200 : 2600);
}

// ------------------------------------------------------------------------------------------------ clipboard
// Copy / paste works across pages and across editor tabs of the same site (localStorage); ids are re-minted on paste.
const CLIP_KEY = "synapse-editor-clip";
let clip: Node[] | null = null;
export function copyNodes(nodes: Node[]): void {
  clip = structuredClone(nodes);
  try {
    localStorage.setItem(CLIP_KEY, JSON.stringify({ v: 1, site: state.bundle?.site.subdomain, nodes: clip }));
  } catch { /* storage may be off: memory only */ }
}
export function clipboard(): Node[] | null {
  try {
    const raw = localStorage.getItem(CLIP_KEY);
    if (raw) {
      const v = JSON.parse(raw) as { v?: number; site?: string; nodes?: Node[] };
      if (v.v === 1 && v.site === state.bundle?.site.subdomain && Array.isArray(v.nodes)) return v.nodes;
    }
  } catch { /* fall back to memory */ }
  return clip;
}
/** Fresh copies of the clipboard nodes for the open page. */
export function pasteNodes(): Node[] | null {
  const c = clipboard();
  if (!c?.length) return null;
  const used = forestIds(forestOf());
  return c.map((n) => reMint(n, used));
}

// ------------------------------------------------------------------------------------------------ media
export function addMedia(m: MediaRow): void {
  setState((s) => (s.bundle ? { bundle: { ...s.bundle, media: [m, ...s.bundle.media.filter((x) => x.file !== m.file)] } } : {}));
}
export function patchMedia(file: string, patch: Partial<MediaRow>): void {
  setState((s) => (s.bundle ? { bundle: { ...s.bundle, media: s.bundle.media.map((x) => (x.file === file ? { ...x, ...patch } : x)) } } : {}));
}

export function openMedia(pick: ((m: MediaRow) => void) | null, stock: ((s: Stock) => void) | null = null): void {
  setState({ dialog: "media", mediaPick: pick, stockPick: stock });
}
