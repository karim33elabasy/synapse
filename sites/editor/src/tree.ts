// Builder v2 tree operations of the editor (spec 025 Phase B, T101/T103/T107/T108). Pure functions over the page
// "forest" (the page's sections plus the site header / footer of the home page): every edit returns a new forest and
// shares what did not change, so undo / redo is a list of snapshots and React can compare by reference.
//
// Nesting rules come from the catalogue (sites/src/catalog.ts): page → section → row → column → element | widget.
// Drops are never refused for nesting: a node dropped where it cannot live is wrapped (an element on the page gets a
// section, a row and a column) or lifted to the nearest place it can live (a section dropped into a column lands after
// that column's section). The validator's `bad_nesting` / `bad_layout` / `empty_section` are therefore unreachable.

import { BREAKPOINTS, LAYOUTS, LIMITS, NODES, STYLE_KEYS } from "../../src/catalog.ts";
import type { Bp, Node, Style, StyleProps } from "../../src/catalog.ts";
import { settleExamples } from "../../src/examples.ts";

export type Kind = "root" | "section" | "row" | "column" | "item";
export type Where = "header" | "footer" | "sections";

/** The page being edited: its sections and, read from the home page, the site's header and footer. */
export interface Forest {
  sections: Node[];
  header?: Node;
  footer?: Node;
}

/** Where a node goes: inside `parent` (a node id, or "root" for the page's section list) at `index`. */
export interface Target {
  parent: string;
  index: number;
}

export const ROOT = "root";

export function kindOf(type: string): Kind {
  const k = NODES[type]?.kind;
  if (k === "section" || k === "row" || k === "column") return k;
  return "item";
}

/** What a container of this kind holds. */
const CHILD: Record<Kind, Kind | null> = { root: "section", section: "row", row: "column", column: "item", item: null };
export const canHold = (parent: Kind, child: Kind) => CHILD[parent] === child;

// ------------------------------------------------------------------------------------------------ ids
const ID_CHARS = "abcdefghijklmnopqrstuvwxyz0123456789";
/** A fresh node id (`^[a-z0-9]{1,12}$`, starts with a letter) not in `used`; it is added to `used`. */
export function mintId(used: Set<string>, rnd: () => number = Math.random): string {
  for (;;) {
    let id = ID_CHARS[Math.floor(rnd() * 26)];
    for (let i = 0; i < 7; i++) id += ID_CHARS[Math.floor(rnd() * 36)];
    if (!used.has(id)) {
      used.add(id);
      return id;
    }
  }
}

export function collectIds(n: Node | undefined | null, out = new Set<string>()): Set<string> {
  if (!n) return out;
  out.add(n.id);
  for (const c of n.children ?? []) collectIds(c, out);
  return out;
}

export function forestIds(f: Forest): Set<string> {
  const out = new Set<string>();
  collectIds(f.header, out);
  collectIds(f.footer, out);
  for (const s of f.sections) collectIds(s, out);
  return out;
}

/** A deep copy with every id replaced by a fresh one (copy / paste, duplicate, library sections, saved blocks). */
export function reMint(n: Node, used: Set<string>): Node {
  const copy: Node = { ...structuredClone(n), id: mintId(used) };
  if (n.children) copy.children = n.children.map((c) => reMint(c, used));
  return copy;
}

export function countNodes(n: Node | undefined): number {
  if (!n) return 0;
  return 1 + (n.children ?? []).reduce((a, c) => a + countNodes(c), 0);
}

// ------------------------------------------------------------------------------------------------ lookup
export interface Found {
  node: Node;
  /** Parent node, or null for a top-level section (or the header / footer). */
  parent: Node | null;
  index: number;
  /** Ancestors from the top-level section down to the parent. */
  path: Node[];
  where: Where;
}

function search(list: Node[], id: string, path: Node[], where: Where): Found | null {
  for (let i = 0; i < list.length; i++) {
    const n = list[i];
    if (n.id === id) return { node: n, parent: path.length ? path[path.length - 1] : null, index: i, path, where };
    if (n.children?.length) {
      const r = search(n.children, id, [...path, n], where);
      if (r) return r;
    }
  }
  return null;
}

export function find(f: Forest, id: string): Found | null {
  return search(f.sections, id, [], "sections") ??
    (f.header ? search([f.header], id, [], "header") : null) ??
    (f.footer ? search([f.footer], id, [], "footer") : null);
}

/** The top-level section (or header / footer block) holding a node. */
export function topOf(f: Forest, id: string): Node | null {
  const r = find(f, id);
  if (!r) return null;
  return r.path[0] ?? r.node;
}

export function isChrome(f: Forest, id: string): boolean {
  return find(f, id)?.where !== "sections";
}

// ------------------------------------------------------------------------------------------------ immutable update
/** Replaces the node `id` by `fn(node)` (null removes it); returns the same forest when nothing matched. */
export function mapNode(f: Forest, id: string, fn: (n: Node) => Node | null): Forest {
  let hit = false;
  const walk = (list: Node[]): Node[] => {
    let changed = false;
    const out: Node[] = [];
    for (const n of list) {
      if (n.id === id) {
        hit = changed = true;
        const r = fn(n);
        if (r) out.push(r);
        continue;
      }
      if (n.children?.length) {
        const kids = walk(n.children);
        if (kids !== n.children) {
          changed = true;
          out.push({ ...n, children: kids });
          continue;
        }
      }
      out.push(n);
    }
    return changed ? out : list;
  };
  const sections = walk(f.sections);
  if (hit) return { ...f, sections };
  for (const k of ["header", "footer"] as const) {
    const n = f[k];
    if (!n) continue;
    const r = walk([n]);
    if (hit) {
      const next = { ...f };
      if (r.length) next[k] = r[0];
      else delete next[k];
      return next;
    }
  }
  return f;
}

function childrenOf(f: Forest, parent: string): Node[] | null {
  if (parent === ROOT) return f.sections;
  return find(f, parent)?.node.children ?? null;
}

function setChildren(f: Forest, parent: string, kids: Node[]): Forest {
  if (parent === ROOT) return { ...f, sections: kids };
  return mapNode(f, parent, (n) => ({ ...n, children: kids }));
}

function kindAt(f: Forest, parent: string): Kind | null {
  if (parent === ROOT) return "root";
  const r = find(f, parent);
  return r ? kindOf(r.node.type) : null;
}

// ------------------------------------------------------------------------------------------------ rows and layouts
/** The equal layout for `n` columns. */
export const equalLayout = (n: number) => ["1", "1-1", "1-1-1", "1-1-1-1"][Math.max(1, Math.min(4, n)) - 1];

/**
 * A row with another layout: new columns are empty; when there are fewer columns, the items of the removed ones move
 * into the last kept column (nothing is lost).
 */
export function withLayout(row: Node, layout: string, used: Set<string>): Node {
  const want = LAYOUTS[layout]?.length ?? 1;
  const cols = [...(row.children ?? [])];
  while (cols.length < want) cols.push({ id: mintId(used), type: "column", children: [] });
  if (cols.length > want) {
    const extra = cols.splice(want).flatMap((c) => c.children ?? []);
    const last = cols[want - 1];
    cols[want - 1] = { ...last, children: [...(last.children ?? []), ...extra].slice(0, LIMITS.itemsPerColumn) };
  }
  return { ...row, props: { ...(row.props ?? {}), layout: LAYOUTS[layout] ? layout : equalLayout(want) }, children: cols };
}

export function setLayout(f: Forest, rowId: string, layout: string, used = forestIds(f)): Forest {
  return mapNode(f, rowId, (r) => (r.type === "row" ? withLayout(r, layout, used) : r));
}

/** A row whose column count changed by hand keeps a layout of that many columns (equal split). */
function fixRow(row: Node): Node {
  const n = row.children?.length ?? 0;
  const cur = typeof row.props?.layout === "string" ? row.props.layout : "1";
  if ((LAYOUTS[cur]?.length ?? 1) === n) return row;
  return { ...row, props: { ...(row.props ?? {}), layout: equalLayout(n) } };
}

// ------------------------------------------------------------------------------------------------ wrapping
/** A node made to fit a container of `parentKind`: wrapped in column / row / section as needed. */
export function wrapTo(node: Node, parentKind: Kind, used: Set<string>): Node {
  let n = node;
  let k = kindOf(n.type);
  const order: Kind[] = ["item", "column", "row", "section", "root"];
  // Wrap upwards until `n` is what the parent holds.
  while (CHILD[parentKind] !== k) {
    const i = order.indexOf(k);
    if (i < 0 || i >= order.length - 2) break;
    const up = order[i + 1];
    if (up === "column") n = { id: mintId(used), type: "column", children: [n] };
    else if (up === "row") n = { id: mintId(used), type: "row", props: { layout: "1" }, children: [n] };
    else if (up === "section") n = { id: mintId(used), type: "section", props: { width: "boxed" }, children: [n] };
    k = up;
  }
  return n;
}

/**
 * Where a node of `kind` really goes for a requested target: deeper than it can live → lifted after the ancestor of the
 * right level; shallower → kept (the node is wrapped by `insert`). A column only lives in a row with room (≤ 4).
 */
export function resolveTarget(f: Forest, kind: Kind, t: Target): Target {
  const rank: Record<Kind, number> = { root: 0, section: 1, row: 2, column: 3, item: 4 };
  let cur = t;
  for (let guard = 0; guard < 6; guard++) {
    const pk = kindAt(f, cur.parent);
    if (!pk) return { parent: ROOT, index: f.sections.length };
    // The parent may hold `kind` (or something that wraps it): stop.
    if (rank[pk] < rank[kind]) return cur;
    // Too deep: insert after the parent, one level up.
    const r = find(f, cur.parent)!;
    cur = { parent: r.parent ? r.parent.id : r.where === "sections" ? ROOT : r.node.id, index: r.index + 1 };
    if (r.where !== "sections" && !r.parent) return { parent: ROOT, index: r.where === "header" ? 0 : f.sections.length };
  }
  return cur;
}

/** A section whose anchor (`#hero`) is already used on the page gets a free one (`hero-2`): anchors are unique. */
export function uniqueAnchor(f: Forest, n: Node): Node {
  const a = n.props?.anchor;
  if (n.type !== "section" || typeof a !== "string") return n;
  const taken = new Set([...f.sections, f.header, f.footer].filter((x): x is Node => !!x && x.id !== n.id).map((x) => x.props?.anchor).filter((x) => typeof x === "string"));
  if (!taken.has(a)) return n;
  const base = a.replace(/-\d+$/, "").slice(0, 27);
  let i = 2;
  while (taken.has(`${base}-${i}`)) i++;
  return { ...n, props: { ...n.props, anchor: `${base}-${i}` } };
}

// ------------------------------------------------------------------------------------------------ insert / remove / move
export interface Result {
  forest: Forest;
  /** The node to select after the edit. */
  select: string | null;
}

/** Inserts `node` (ids must already be fresh) at `t`, wrapped or lifted as the rules say. */
export function insert(f: Forest, node: Node, t: Target, used = forestIds(f)): Result {
  const kind = kindOf(node.type);
  const at = resolveTarget(f, kind, t);
  const pk = kindAt(f, at.parent) ?? "root";
  // Columns join a row (its layout follows the new count); never more than four.
  if (kind === "column" && pk === "row") {
    const kids = childrenOf(f, at.parent) ?? [];
    if (kids.length >= 4) return { forest: f, select: null };
    const next = [...kids];
    next.splice(Math.max(0, Math.min(at.index, next.length)), 0, node);
    const f2 = mapNode(f, at.parent, (r) => fixRow({ ...r, children: next }));
    return { forest: f2, select: node.id };
  }
  // An element dropped between columns becomes a new column of that row (up to four), else a new row after it.
  if (pk === "row" && kind !== "column") {
    const r = find(f, at.parent)!;
    const cols = r.node.children ?? [];
    if (cols.length < 4) {
      const col: Node = kind === "item" ? { id: mintId(used), type: "column", children: [node] } : wrapTo(node, "row", used);
      if (kind === "item") {
        const next = [...cols];
        next.splice(Math.max(0, Math.min(at.index, next.length)), 0, col);
        return { forest: mapNode(f, at.parent, (x) => fixRow({ ...x, children: next })), select: node.id };
      }
    }
    return insert(f, node, { parent: r.parent!.id, index: r.index + 1 }, used);
  }
  const placed = pk === "root" ? uniqueAnchor(f, wrapTo(node, pk, used)) : wrapTo(node, pk, used);
  const kids = childrenOf(f, at.parent) ?? [];
  if (pk === "root" && kids.length >= LIMITS.sections) return { forest: f, select: null };
  if (pk === "section" && kids.length >= LIMITS.rowsPerSection) return { forest: f, select: null };
  if (pk === "column" && kids.length >= LIMITS.itemsPerColumn) return { forest: f, select: null };
  const next = [...kids];
  next.splice(Math.max(0, Math.min(at.index, next.length)), 0, placed);
  return { forest: setChildren(f, at.parent, next), select: node.id };
}

/**
 * Removes nodes. A section left without rows goes too, a row without columns goes too, and a row losing a column
 * keeps an equal layout of the columns left. The site header and footer blocks themselves are not removed here.
 */
export function remove(f: Forest, ids: string[]): Forest {
  let out = f;
  for (const id of ids) {
    const r = find(out, id);
    if (!r) continue;
    if (!r.parent && r.where !== "sections") continue; // header / footer block: cleared, not removed (see clearChrome)
    out = mapNode(out, id, () => null);
    // Clean up empty containers upwards.
    for (let i = r.path.length - 1; i >= 0; i--) {
      const p = find(out, r.path[i].id);
      if (!p) break;
      const k = kindOf(p.node.type);
      const n = p.node.children?.length ?? 0;
      if (k === "row") {
        if (n === 0) {
          out = mapNode(out, p.node.id, () => null);
          continue;
        }
        out = mapNode(out, p.node.id, fixRow);
        break;
      }
      if (k === "section" && n === 0) {
        if (!p.parent && p.where !== "sections") break;
        out = mapNode(out, p.node.id, () => null);
        continue;
      }
      break;
    }
  }
  return out;
}

function hasItems(n: Node): boolean {
  return (n.children ?? []).some((c) => kindOf(c.type) === "item" || hasItems(c));
}

function contains(n: Node, id: string): boolean {
  return n.id === id || (n.children ?? []).some((c) => contains(c, id));
}

/** Moves a node to a target (same rules as insert). Moving into its own subtree is ignored. */
export function move(f: Forest, id: string, t: Target): Result {
  const r = find(f, id);
  if (!r) return { forest: f, select: null };
  if (!r.parent && r.where !== "sections") return { forest: f, select: null };
  if (t.parent !== ROOT) {
    const into = find(f, t.parent);
    if (!into || contains(r.node, t.parent)) return { forest: f, select: id };
  }
  const kind = kindOf(r.node.type);
  const at = resolveTarget(f, kind, t);
  // Index shift when moving down inside the same parent.
  const sameParent = (r.parent?.id ?? (r.where === "sections" ? ROOT : null)) === at.parent;
  let index = at.index;
  if (sameParent && r.index < index) index--;
  if (sameParent && r.index === index) return { forest: f, select: id };
  // The place is kept as "before this sibling": removing the node may remove emptied containers and shift indexes.
  const sibs = (childrenOf(f, at.parent) ?? []).filter((n) => n.id !== id);
  const before = sibs[Math.max(0, Math.min(index, sibs.length))]?.id ?? null;
  let removed = remove(f, [id]);
  // The target parent may have disappeared (it was the emptied container): nothing moves.
  if (at.parent !== ROOT && !find(removed, at.parent)) return { forest: f, select: id };
  const after = childrenOf(removed, at.parent) ?? [];
  const bi = before ? after.findIndex((n) => n.id === before) : -1;
  index = bi >= 0 ? bi : after.length;
  if (kind === "column" && !sameParent) {
    const pk = kindAt(removed, at.parent);
    if (pk !== "row" || (childrenOf(removed, at.parent)?.length ?? 4) >= 4) {
      // Not into another row: move its items instead, wrapped in a new row of one column.
      const used = forestIds(removed);
      const row: Node = { id: mintId(used), type: "row", props: { layout: "1" }, children: [r.node] };
      return insert(removed, row, { parent: at.parent, index }, used);
    }
  }
  const res = insert(removed, r.node, { parent: at.parent, index });
  if (res.select === null) return { forest: f, select: id };
  removed = res.forest;
  // The section the node came from is left with nothing to show: it goes too (an item moved out of its own section).
  const from = r.path[0];
  if (from && r.where === "sections" && kind === "item") {
    const left = find(removed, from.id)?.node;
    if (left && !hasItems(left)) removed = { ...removed, sections: removed.sections.filter((s) => s.id !== from.id) };
  }
  return { forest: removed, select: id };
}

/** Moves a node one place up (-1) or down (+1) among its siblings. */
export function nudge(f: Forest, id: string, dir: -1 | 1): Result {
  const r = find(f, id);
  if (!r) return { forest: f, select: null };
  const parent = r.parent?.id ?? (r.where === "sections" ? ROOT : null);
  if (!parent) return { forest: f, select: id };
  const sibs = childrenOf(f, parent) ?? [];
  const j = r.index + dir;
  if (j < 0 || j >= sibs.length) return { forest: f, select: id };
  const next = [...sibs];
  [next[r.index], next[j]] = [next[j], next[r.index]];
  return { forest: setChildren(f, parent, next), select: id };
}

/** Duplicates a node right after itself (fresh ids). A column is duplicated only while its row has room. */
export function duplicate(f: Forest, id: string, used = forestIds(f)): Result {
  const r = find(f, id);
  if (!r || (!r.parent && r.where !== "sections")) return { forest: f, select: null };
  const copy = reMint(r.node, used);
  const parent = r.parent?.id ?? ROOT;
  return insert(f, copy, { parent, index: r.index + 1 }, used);
}

// ------------------------------------------------------------------------------------------------ props and styles
export function setProps(f: Forest, id: string, patch: Record<string, unknown>): Forest {
  return mapNode(f, id, (n) => {
    const props = { ...(n.props ?? {}) };
    for (const [k, v] of Object.entries(patch)) {
      if (v === undefined || v === null || v === "") delete props[k];
      else props[k] = v;
    }
    // An edited example value (template price, quote, payer) becomes the owner's own: its `example` flag goes.
    const settled = settleExamples(n.type, (n.props ?? {}) as Record<string, unknown>, props, patch);
    const out: Node = { ...n, props: settled };
    if (!Object.keys(settled).length) delete out.props;
    return out;
  });
}

/** The style a breakpoint shows: desktop, then tablet, then phone override what is above them (`cols` does not cascade). */
export function effective(style: Style | undefined, bp: Bp): StyleProps {
  const s = style ?? {};
  const out: StyleProps = { ...(s.desktop ?? {}) };
  if (bp !== "desktop") {
    delete out.cols;
    Object.assign(out, s.tablet ?? {});
  }
  if (bp === "phone") {
    delete out.cols;
    Object.assign(out, s.phone ?? {});
  }
  if (bp === "desktop") Object.assign(out, {});
  return out;
}

/** Which breakpoint a key's value comes from on `bp` (null: not set anywhere above). */
export function sourceOf(style: Style | undefined, bp: Bp, key: string): Bp | null {
  const s = style ?? {};
  const order = BREAKPOINTS.slice(0, BREAKPOINTS.indexOf(bp) + 1).reverse();
  for (const b of order) {
    if (key === "cols" && b !== bp) continue;
    if (s[b] && key in (s[b] as Record<string, unknown>)) return b;
  }
  return null;
}

/** Sets (or, with `undefined`, clears) one style key on one breakpoint. Empty objects are dropped. */
export function withStyle(style: Style | undefined, bp: Bp, key: string, value: unknown): Style | undefined {
  const s: Style = { ...(style ?? {}) };
  if ((["anim", "delay", "cls", "sticky"] as string[]).includes(key)) {
    if (value === undefined || value === false || value === "none" || (Array.isArray(value) && !value.length)) delete (s as Record<string, unknown>)[key];
    else (s as Record<string, unknown>)[key] = value;
  } else {
    if (!STYLE_KEYS[key]) return style;
    const layer = { ...((s[bp] ?? {}) as Record<string, unknown>) };
    if (value === undefined) delete layer[key];
    else layer[key] = value;
    if (Object.keys(layer).length) (s as Record<string, unknown>)[bp] = layer;
    else delete s[bp];
  }
  return Object.keys(s).length ? s : undefined;
}

export function setStyle(f: Forest, id: string, bp: Bp, key: string, value: unknown): Forest {
  return mapNode(f, id, (n) => {
    const style = withStyle(n.style, bp, key, value);
    const out: Node = { ...n };
    if (style) out.style = style;
    else delete out.style;
    return out;
  });
}

/** Clears every override of one breakpoint (tablet / phone "reset to the larger screen"). */
export function resetBreakpoint(f: Forest, id: string, bp: Bp): Forest {
  return mapNode(f, id, (n) => {
    if (!n.style?.[bp]) return n;
    const style = { ...n.style };
    delete style[bp];
    const out: Node = { ...n, style };
    if (!Object.keys(style).length) delete out.style;
    return out;
  });
}

// ------------------------------------------------------------------------------------------------ navigation
/** The node arrows lead to: up / down = previous / next sibling, left / right (RTL aware by caller) = parent / first child. */
export function neighbour(f: Forest, id: string, dir: "prev" | "next" | "parent" | "child"): string | null {
  const r = find(f, id);
  if (!r) return null;
  if (dir === "parent") return r.parent?.id ?? null;
  if (dir === "child") return r.node.children?.[0]?.id ?? null;
  const sibs = r.parent ? r.parent.children ?? [] : r.where === "sections" ? f.sections : [];
  const j = r.index + (dir === "next" ? 1 : -1);
  return sibs[j]?.id ?? null;
}

/** Every node in document order with its depth (the layers tree). */
export function flatten(f: Forest): { node: Node; depth: number; where: Where }[] {
  const out: { node: Node; depth: number; where: Where }[] = [];
  const walk = (n: Node, depth: number, where: Where) => {
    out.push({ node: n, depth, where });
    for (const c of n.children ?? []) walk(c, depth + 1, where);
  };
  if (f.header) walk(f.header, 0, "header");
  for (const s of f.sections) walk(s, 0, "sections");
  if (f.footer) walk(f.footer, 0, "footer");
  return out;
}

/** The node a new item from the palette goes into when nothing is targeted: the selected column, the selected item's
 * column (after it), or the end of the page. */
export function defaultTarget(f: Forest, selected: string | null): Target {
  if (!selected) return { parent: ROOT, index: f.sections.length };
  const r = find(f, selected);
  if (!r) return { parent: ROOT, index: f.sections.length };
  const k = kindOf(r.node.type);
  if (k === "column" || k === "row" || k === "section") return { parent: r.node.id, index: r.node.children?.length ?? 0 };
  return { parent: r.parent!.id, index: r.index + 1 };
}
