// Pure helpers of the picture library (spec 025 T302): where a picture is used, and the library's view (search,
// folder, filter, sort). Unit-tested in test/phase_c.test.ts.

import type { PageDraftV2 } from "../../src/index.ts";
import type { MediaRef, MediaRow } from "./api.ts";

/** Pages whose working draft (the editor's, newer than the server's) uses a picture. */
export function draftUses(url: string, working: Record<string, PageDraftV2>): string[] {
  return Object.entries(working).filter(([, d]) => JSON.stringify(d).includes(url)).map(([id]) => id);
}

/** Every use of a picture: the working drafts plus what the server knows (rollback versions, theme, blocks). */
export function usesOf(m: MediaRow, working: Record<string, PageDraftV2>, theme: unknown): MediaRef[] {
  const out: MediaRef[] = draftUses(m.url, working).map((id) => ({ src: "draft", ref: id, label: id }));
  for (const r of m.refs ?? []) if (r.src !== "draft" && r.src !== "theme") out.push(r);
  if (JSON.stringify(theme ?? {}).includes(m.url)) out.push({ src: "theme", ref: "theme", label: "theme" });
  return out;
}

export type Sort = "new" | "old" | "big" | "small";
export type Filter = "all" | "used" | "unused" | "noalt";
export const NO_FOLDER = "\u0000";

/** Search, folder, filter and sort of the library (pure; unit-tested). */
export function viewOf(media: MediaRow[], o: { q: string; folder: string | null; filter: Filter; sort: Sort; used: (m: MediaRow) => boolean }): MediaRow[] {
  const n = o.q.trim().toLowerCase();
  const list = media.filter((m) => {
    if (n && !m.file.includes(n) && !Object.values(m.alt ?? {}).some((a) => a.toLowerCase().includes(n)) && !(m.folder ?? "").toLowerCase().includes(n)) return false;
    if (o.folder === NO_FOLDER ? !!m.folder : o.folder !== null && (m.folder ?? "").toLowerCase() !== o.folder.toLowerCase()) return false;
    if (o.filter === "used" && !o.used(m)) return false;
    if (o.filter === "unused" && o.used(m)) return false;
    if (o.filter === "noalt" && Object.values(m.alt ?? {}).some((a) => a.trim())) return false;
    return true;
  });
  const size = (m: MediaRow) => m.bytes + (m.variant_bytes ?? 0);
  const at = (m: MediaRow) => m.at ?? "";
  return list.sort((a, b) => o.sort === "big" ? size(b) - size(a) : o.sort === "small" ? size(a) - size(b)
    : o.sort === "old" ? at(a).localeCompare(at(b)) : at(b).localeCompare(at(a)));
}

