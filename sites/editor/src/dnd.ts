// Drag and drop (spec 025 T103): one pointer-driven drag session for every source (palette tiles, ready sections,
// saved blocks, the layers tree, nodes on the canvas). A blue ghost follows the pointer; while it is over the canvas a
// shield covers the frame and the canvas answers "where would it go" (an insertion line or a dashed drop zone) from the
// real page layout. Files from the computer are native drags handled by the canvas itself.

import type { Node } from "../../src/index.ts";
import { addNode, moveNode } from "./actions.ts";
import { forestOf, setState } from "./state.ts";
import type { Kind, Target } from "./tree.ts";
import { find, kindOf } from "./tree.ts";

export type DragSource =
  | { kind: "tile"; type: string; label: string; icon: string }
  | { kind: "node"; id: string; label: string; icon: string }
  | { kind: "ready"; node: Node; label: string; icon: string };

export interface DropHit {
  target: Target;
  /** Indicator in canvas document coordinates: a line, or a zone (dashed box). */
  line?: { x: number; y: number; w: number; h: number };
  zone?: { x: number; y: number; w: number; h: number };
}

/** Implemented by the canvas (registered when it mounts) and the layers tree. */
export interface DropProvider {
  /** Client coordinates → a drop target for a node of this kind, or null when the pointer is not over it. */
  hit(x: number, y: number, kind: Kind, src: DragSource): DropHit | null;
  show(h: DropHit | null): void;
  /** Scrolls itself when the pointer nears its edge. */
  edge?(x: number, y: number): void;
}

const providers = new Set<DropProvider>();
export const registerDrop = (p: DropProvider): (() => void) => {
  providers.add(p);
  return () => void providers.delete(p);
};

export interface DragView {
  src: DragSource;
  x: number;
  y: number;
  over: boolean;
}
let view: DragView | null = null;
const listeners = new Set<() => void>();
export const dragView = () => view;
export const onDrag = (fn: () => void): (() => void) => {
  listeners.add(fn);
  return () => void listeners.delete(fn);
};
const emit = () => listeners.forEach((f) => f());

export const kindOfSource = (src: DragSource): Kind => {
  if (src.kind === "tile") return kindOf(src.type);
  if (src.kind === "ready") return kindOf(src.node.type);
  const n = find(forestOf(), src.id)?.node;
  return n ? kindOf(n.type) : "item";
};

/**
 * Starts a drag from a pointerdown. It becomes a drag after 5 px of movement; a click (no movement) calls `onClick`.
 */
export function beginDrag(e: { clientX: number; clientY: number; pointerId?: number }, src: DragSource, onClick?: () => void): void {
  const x0 = e.clientX, y0 = e.clientY;
  let started = false;
  let hit: DropHit | null = null;
  let owner: DropProvider | null = null;
  const kind = kindOfSource(src);
  const move = (ev: PointerEvent) => {
    if (!started) {
      if (Math.hypot(ev.clientX - x0, ev.clientY - y0) < 5) return;
      started = true;
      document.body.classList.add("ed-dragging");
      setState({ editing: null });
    }
    ev.preventDefault();
    let found: DropHit | null = null;
    let by: DropProvider | null = null;
    for (const p of providers) {
      const h = p.hit(ev.clientX, ev.clientY, kind, src);
      if (h) {
        found = h;
        by = p;
        break;
      }
    }
    if (owner && owner !== by) owner.show(null);
    owner = by;
    hit = found;
    by?.show(found);
    for (const p of providers) p.edge?.(ev.clientX, ev.clientY);
    view = { src, x: ev.clientX, y: ev.clientY, over: !!found };
    emit();
  };
  const end = (ev: PointerEvent | KeyboardEvent) => {
    window.removeEventListener("pointermove", move, true);
    window.removeEventListener("pointerup", up, true);
    window.removeEventListener("keydown", key, true);
    document.body.classList.remove("ed-dragging");
    owner?.show(null);
    const was = started;
    view = null;
    emit();
    if (ev.type === "keydown") return;
    if (!was) {
      onClick?.();
      return;
    }
    if (!hit) return;
    drop(src, hit.target);
  };
  const up = (ev: PointerEvent) => end(ev);
  const key = (ev: KeyboardEvent) => {
    if (ev.key === "Escape") {
      ev.preventDefault();
      hit = null;
      end(ev);
    }
  };
  window.addEventListener("pointermove", move, true);
  window.addEventListener("pointerup", up, true);
  window.addEventListener("keydown", key, true);
}

export function drop(src: DragSource, t: Target): void {
  if (src.kind === "node") return moveNode(src.id, t);
  const id = addNode(src.kind === "tile" ? src.type : src.node, t);
  if (id) setState({ selected: [id] });
}
