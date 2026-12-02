// Pure helpers of the picture library (spec 025 T302): where a picture is used, and the library's view (search,
// folder, filter, sort). Unit-tested in test/phase_c.test.ts.

import type { MediaSizes, PageDraftV2 } from "../../src/index.ts";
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


/** The renderer's picture sizes (`RenderOptions.media`) from the library rows, so the canvas and the checks see what
 * the published page will load. */
export function mediaSizes(rows: MediaRow[] | undefined): MediaSizes {
  const out: MediaSizes = {};
  for (const m of rows ?? []) out[m.file] = { w: m.width, h: m.height, v: (m.variants ?? []).map((v) => v.w) };
  return out;
}

export interface ImageWeight {
  /** Pictures of the page by file, with the bytes a phone downloads (smallest fitting size) and a desktop. */
  files: { file: string; bytes: number; phone: number; sized: boolean; known: boolean }[];
  desktop: number;
  phone: number;
}

/** What the pictures of a page weigh (T301 / T306): every `/media/` path the draft holds, against the library. */
export function imageWeight(draft: PageDraftV2, rows: MediaRow[] | undefined): ImageWeight {
  const seen = new Set<string>();
  for (const m of JSON.stringify(draft).matchAll(/\/media\/([0-9a-f]{32}\.(?:webp|jpg|png))/g)) seen.add(m[1]);
  const files = [...seen].map((file) => {
    const r = rows?.find((x) => x.file === file);
    if (!r) return { file, bytes: 0, phone: 0, sized: false, known: false };
    const v = (r.variants ?? []).slice().sort((a, b) => a.w - b.w);
    const phone = v.find((x) => x.w >= 960)?.bytes ?? v[v.length - 1]?.bytes ?? r.bytes;
    return { file, bytes: r.bytes, phone, sized: v.length > 0, known: true };
  });
  return { files, desktop: files.reduce((a, f) => a + f.bytes, 0), phone: files.reduce((a, f) => a + f.phone, 0) };
}
