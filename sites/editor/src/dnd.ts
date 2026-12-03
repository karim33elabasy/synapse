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
  /** Scrolls itself when the pointer nears its edge (faster the closer it is); true when it moved. Called every frame
   * while a drag is on, so holding still near an edge keeps scrolling. */
  edge?(x: number, y: number): boolean | void;
  /** A mouse wheel during a drag at (x, y): scrolls itself and answers true when the point is its own. */
  wheel?(x: number, y: number, dx: number, dy: number): boolean;
}

/** A wheel event's delta in CSS pixels (lines and pages converted). */
export const wheelPx = (e: WheelEvent, page = 800): { dx: number; dy: number } => {
  const k = e.deltaMode === 1 ? 16 : e.deltaMode === 2 ? page : 1;
  return { dx: e.deltaX * k, dy: e.deltaY * k };
};

/** Touch: a press must be held this long (without moving) before it drags; a swipe before then scrolls the panel. */
export const HOLD_MS = 300;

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
 * Starts a drag from a pointerdown. With a mouse or pen it becomes a drag after 5 px of movement; with a finger only
 * after a press held still for HOLD_MS (a swipe before that scrolls the panel: the sources are `touch-action: pan-y`).
 * A click / tap (no movement) calls `onClick`. While the drag is on, a frame loop scrolls the provider under the
 * pointer near its edge (even when the pointer holds still) and the mouse wheel scrolls the canvas or the layers.
 */
export function beginDrag(e: { clientX: number; clientY: number; pointerId?: number; pointerType?: string }, src: DragSource, onClick?: () => void,
  opts?: { hold?: boolean }): void {
  const x0 = e.clientX, y0 = e.clientY;
  // A drag handle (touch-action: none) needs no hold.
  const touch = e.pointerType === "touch" && opts?.hold !== false;
  let started = false;
  let armed = !touch;
  let done = false;
  let hit: DropHit | null = null;
  let owner: DropProvider | null = null;
  let lx = x0, ly = y0;
  let raf = 0;
  const kind = kindOfSource(src);
  const retarget = () => {
    let found: DropHit | null = null;
    let by: DropProvider | null = null;
    for (const p of providers) {
      const h = p.hit(lx, ly, kind, src);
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
    view = { src, x: lx, y: ly, over: !!found };
    emit();
  };
  const loop = () => {
    if (done || !started) return;
    let moved = false;
    for (const p of providers) if (p.edge?.(lx, ly)) moved = true;
    if (moved) retarget();
    raf = requestAnimationFrame(loop);
  };
  const start = () => {
    started = true;
    document.body.classList.add("ed-dragging");
    setState({ editing: null });
    raf = requestAnimationFrame(loop);
  };
  // Touch: held long enough → the drag is armed (the next touchmove is cancelled so the panel does not pan).
  const hold = touch ? window.setTimeout(() => {
    armed = true;
    start();
    retarget();
  }, HOLD_MS) : 0;
  const move = (ev: PointerEvent) => {
    lx = ev.clientX;
    ly = ev.clientY;
    if (!started) {
      const far = Math.hypot(ev.clientX - x0, ev.clientY - y0);
      if (!armed) {
        // A finger that moves before the hold is a scroll: let the browser have it.
        if (far > 8) end(ev, true);
        return;
      }
      if (far < 5) return;
      start();
    }
    ev.preventDefault();
    retarget();
  };
  const touchMove = (ev: TouchEvent) => {
    if (armed && ev.cancelable) ev.preventDefault();
  };
  const wheel = (ev: WheelEvent) => {
    if (!started || ev.ctrlKey) return;
    const { dx, dy } = wheelPx(ev);
    for (const p of providers) {
      if (p.wheel?.(ev.clientX, ev.clientY, dx, dy)) {
        ev.preventDefault();
        ev.stopPropagation();
        lx = ev.clientX;
        ly = ev.clientY;
        requestAnimationFrame(retarget);
        return;
      }
    }
  };
  const end = (ev: PointerEvent | KeyboardEvent, cancel = false) => {
    if (done) return;
    done = true;
    clearTimeout(hold);
    cancelAnimationFrame(raf);
    window.removeEventListener("pointermove", move, true);
    window.removeEventListener("pointerup", up, true);
    window.removeEventListener("pointercancel", cancelled, true);
    window.removeEventListener("keydown", key, true);
    window.removeEventListener("wheel", wheel, true);
    window.removeEventListener("touchmove", touchMove, true);
    window.removeEventListener("contextmenu", noMenu, true);
    document.body.classList.remove("ed-dragging");
    owner?.show(null);
    const was = started;
    view = null;
    emit();
    if (cancel || ev.type === "keydown") return;
    if (!was) {
      onClick?.();
      return;
    }
    if (!hit) return;
    drop(src, hit.target);
  };
  const up = (ev: PointerEvent) => end(ev);
  const cancelled = (ev: PointerEvent) => end(ev, true);
  const noMenu = (ev: Event) => {
    if (armed) ev.preventDefault();
  };
  const key = (ev: KeyboardEvent) => {
    if (ev.key === "Escape") {
      ev.preventDefault();
      hit = null;
      end(ev);
    }
  };
  window.addEventListener("pointermove", move, true);
  window.addEventListener("pointerup", up, true);
  window.addEventListener("pointercancel", cancelled, true);
  window.addEventListener("keydown", key, true);
  window.addEventListener("wheel", wheel, { capture: true, passive: false });
  if (e.pointerType === "touch") {
    window.addEventListener("touchmove", touchMove, { capture: true, passive: false });
    window.addEventListener("contextmenu", noMenu, true);
  }
}

export function drop(src: DragSource, t: Target): void {
  if (src.kind === "node") return moveNode(src.id, t);
  const id = addNode(src.kind === "tile" ? src.type : src.node, t);
  if (id) setState({ selected: [id] });
}
