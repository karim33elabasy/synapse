// Editor commands shared by the canvas toolbar, the context menu, the keyboard, the layers tree and the panels.

import { newNode, NODES } from "../../src/index.ts";
import type { Bp, Node } from "../../src/index.ts";
import { ApiError, deriveMedia, saveBlock, uploadImage, uploadVariant } from "./api.ts";
import type { MediaRow } from "./api.ts";
import { fill } from "./i18n.ts";
import { makeVariants, prepareImage } from "./media.ts";
import {
  addMedia, copyNodes, edit, forestOf, getState, pasteNodes, patchMedia, select, setState, T, toast,
} from "./state.ts";
import {
  defaultTarget, duplicate, effective, find, forestIds, insert, kindOf, mintId, move, neighbour, nudge, remove, reMint,
  resetBreakpoint, ROOT, setLayout, setProps, setStyle,
} from "./tree.ts";
import type { Forest, Target } from "./tree.ts";
import { canvasBp } from "./util.ts";

const fresh = (type: string, layout?: string) => {
  const used = forestIds(forestOf());
  return newNode(type, () => mintId(used), layout);
};

/** Adds a node (new from a tile, or a ready section / block / AI answer) at a target or after the selection. */
export function addNode(n: Node | string, target?: Target, layout?: string): string | null {
  const node = typeof n === "string" ? fresh(n, layout) : reMint(n, forestIds(forestOf()));
  let picked: string | null = null;
  const ok = edit((f) => {
    const r = insert(f, node, target ?? defaultTarget(f, getState().selected[0] ?? null));
    picked = r.select;
    return r;
  });
  if (!ok) toast(T().limit, "warn");
  return ok ? picked : null;
}

export function moveNode(id: string, target: Target): void {
  edit((f) => move(f, id, target));
}

export function removeSelected(): void {
  const s = getState();
  if (!s.selected.length) return;
  const f = forestOf();
  // The next selection: a sibling or the parent of the first removed node.
  const first = s.selected[0];
  const next = neighbour(f, first, "next") ?? neighbour(f, first, "prev") ?? neighbour(f, first, "parent");
  const ok = edit((x) => remove(x, s.selected), { select: next && !s.selected.includes(next) ? [next] : [] });
  if (ok) toast(T().deleted);
}

export function duplicateSelected(): void {
  const id = getState().selected[0];
  if (!id) return;
  edit((f) => duplicate(f, id));
}

export function copySelected(cut = false): void {
  const s = getState();
  const f = forestOf();
  const nodes = s.selected.map((id) => find(f, id)?.node).filter((n): n is Node => !!n);
  if (!nodes.length) return;
  copyNodes(nodes);
  if (cut) removeSelected();
  else toast(T().copied, "ok");
}

/** Pastes after the selection (or inside it when `inside` and it is a container), else at the page end. */
export function paste(inside = false): void {
  const nodes = pasteNodes();
  if (!nodes) return toast(T().nothingToPaste, "warn");
  const sel = getState().selected[0] ?? null;
  let last: string | null = null;
  edit((f) => {
    let cur: Forest = f;
    let t: Target;
    const r = sel ? find(f, sel) : null;
    if (!r) t = { parent: ROOT, index: f.sections.length };
    else if (inside && kindOf(r.node.type) !== "item") t = { parent: r.node.id, index: r.node.children?.length ?? 0 };
    else t = { parent: r.parent?.id ?? ROOT, index: r.index + 1 };
    for (const n of nodes) {
      const res = insert(cur, n, t);
      if (res.select) {
        cur = res.forest;
        last = res.select;
        const at = find(cur, res.select);
        if (at) t = { parent: at.parent?.id ?? ROOT, index: at.index + 1 };
      }
    }
    return { forest: cur, select: last };
  });
  toast(T().pasted, "ok");
}

export function nudgeSelected(dir: -1 | 1): void {
  const id = getState().selected[0];
  if (id) edit((f) => nudge(f, id, dir));
}

export function selectRelative(dir: "prev" | "next" | "parent" | "child"): void {
  const id = getState().selected[0];
  const f = forestOf();
  if (!id) {
    const first = f.sections[0]?.id;
    if (first) select(first);
    return;
  }
  const n = neighbour(f, id, dir);
  if (n) select(n);
}

export const setNodeProps = (id: string, patch: Record<string, unknown>, key?: string) =>
  edit((f) => setProps(f, id, patch), { key: key ?? `p:${id}:${Object.keys(patch).join(",")}` });

export const setNodeStyle = (id: string, key: string, value: unknown, bp: Bp = canvasBp()) =>
  edit((f) => setStyle(f, id, bp, key, value), { key: `s:${id}:${bp}:${key}` });

export const resetNodeBp = (id: string, bp: Bp) => edit((f) => resetBreakpoint(f, id, bp));

export const setRowLayout = (rowId: string, layout: string) => edit((f) => setLayout(f, rowId, layout));

/** Hides (or shows again) the selected nodes on the breakpoint the canvas shows. */
export function toggleHidden(ids = getState().selected): void {
  const bp = canvasBp();
  const f = forestOf();
  const hidden = ids.every((id) => effective(find(f, id)?.node.style, bp).hide === true);
  edit((x) => ids.reduce((acc, id) => setStyle(acc, id, bp, "hide", hidden ? (bp === "desktop" ? undefined : false) : true), x));
}

/** Uploads a picture: resized and re-encoded in the browser, then the signed upload. Quota errors are explained. */
export async function uploadFile(file: File): Promise<MediaRow | null> {
  try {
    return await uploadBlob(await prepareImage(file));
  } catch (e) {
    uploadError(e);
    return null;
  }
}

function uploadError(e: unknown): void {
  const t = T();
  const code = e instanceof ApiError ? e.code : (e as Error).message === "type" ? "not_image" : (e as Error).message === "size" ? "too_large" : "error";
  toast(code === "quota" ? t.quotaErr : `${t.failed} (${t.errCodes[code] ?? code})`, "warn");
  if (code === "quota") setState({ storage: null });
}

/**
 * Stores a prepared picture, then its size variants (480 / 960 / 1600 px WebP, T303) on the same library item.
 * A variant that fails (quota, network) is skipped: the page then uses the picture itself. `from` marks a crop.
 */
export async function uploadBlob(blob: Blob, from?: string): Promise<MediaRow> {
  const m = await uploadImage(blob);
  addMedia({ ...m, usage: 0, refs: [], variants: [], ...(from ? { derived_from: from } : {}) });
  if (from) await deriveMedia(m.file, from).catch(() => null);
  try {
    let variants: MediaRow["variants"] = [];
    for (const v of await makeVariants(blob, m.width)) {
      const r = await uploadVariant(m.file, v.w, v.blob);
      variants = r.variants ?? variants;
    }
    if (variants?.length) patchMedia(m.file, { variants, variant_bytes: variants.reduce((n, v) => n + v.bytes, 0) });
  } catch (e) {
    if (e instanceof ApiError && e.code === "quota") setState({ storage: null });
  }
  setState({ storage: null });
  return m;
}

/** Saves a cropped / rotated copy as a new picture (the original stays until it is unused and deleted). */
export async function uploadCrop(blob: Blob, from: string): Promise<MediaRow | null> {
  try {
    return await uploadBlob(blob, from);
  } catch (e) {
    uploadError(e);
    return null;
  }
}

/** A picture dropped on the canvas: replaces an image's picture, or becomes a new image element at `target`. */
export async function dropImageFile(file: File, target: Target | null, onto: string | null): Promise<void> {
  let id = onto;
  if (!id) {
    id = addNode("image", target ?? undefined);
    if (!id) return;
  }
  const nodeId = id;
  setState((s) => ({ uploading: { ...s.uploading, [nodeId]: true } }));
  const m = await uploadFile(file);
  setState((s) => {
    const u = { ...s.uploading };
    delete u[nodeId];
    return { uploading: u };
  });
  if (!m) return;
  const f = forestOf();
  const n = find(f, nodeId)?.node;
  if (!n) return;
  if (n.type === "image") setNodeProps(nodeId, { src: m.url, w: m.width, h: m.height });
  else if (kindOf(n.type) === "section") setNodeStyle(nodeId, "bg", { ...(n.style?.desktop?.bg ?? {}), img: m.url, size: "cover" }, "desktop");
  select(nodeId);
}

export async function saveSelectedAsBlock(name: string): Promise<boolean> {
  const id = getState().selected[0];
  const f = forestOf();
  const r = id ? find(f, id) : null;
  if (!r) return false;
  const kind = kindOf(r.node.type);
  if (kind !== "section" && kind !== "row") return false;
  try {
    await saveBlock({ name, kind, node: r.node });
    setState({ blocks: null });
    toast(T().blockSaved, "ok");
    return true;
  } catch (e) {
    toast(`${T().failed} (${e instanceof ApiError ? T().errCodes[e.errors[0]?.code ?? e.code] ?? e.code : "error"})`, "warn");
    return false;
  }
}

export const hiddenLabel = (bp: Bp) => fill(T().hiddenOn, { bp: T()[bp] });
export const isContainer = (type: string) => kindOf(type) !== "item";
export const nodeDef = (type: string) => NODES[type];
