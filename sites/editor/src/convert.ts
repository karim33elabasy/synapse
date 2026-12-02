// Page drafts ⇄ Puck data (spec 025 compatibility layer; the full builder UI is Phase B).
// Every draft is a builder v2 tree in the editor: a v1 draft is upgraded when the page is opened (upgrade.ts, the same
// pure function the renderer uses) and saved as v2 at the next autosave. One Puck item per v2 section (type
// `v2section`, or `lib_<key>` when dragged in from the section library); the section node is the item's `node` prop,
// edited by the generic NodeEditor (v2fields.tsx). The page's settings and, on the home page, the site header and
// footer travel in Puck's root props and come back unchanged.

import { isV2, nid, upgradePages } from "../../src/index.ts";
import type { Node, PageDraft, PageDraftV2 } from "../../src/index.ts";
import { getState } from "./store.ts";

export interface PuckItem {
  type: string;
  props: Record<string, unknown> & { id: string };
}
export interface PuckData {
  root: { props: Record<string, unknown> };
  content: PuckItem[];
  zones?: Record<string, PuckItem[]>;
}

/** A page's draft as v2 (upgraded from v1 with the site's other pages, so the footer moves as the renderer moves it). */
export function draftV2(pageId: string, draft: PageDraft | PageDraftV2): PageDraftV2 {
  if (isV2(draft)) return draft;
  const b = getState().bundle;
  const pages = (b?.pages ?? []).map((p) => ({ slug: p.slug, kind: p.kind, draft: p.id === pageId ? draft : p.draft }));
  const style = (b?.site.theme as { style?: string } | undefined)?.style;
  const page = b?.pages.find((p) => p.id === pageId);
  const all = upgradePages(pages.length ? pages : [{ slug: "", kind: "home", draft }], style);
  return (all.find((p) => p.slug === (page?.slug ?? "")) ?? all[0]).draft;
}

export function toPuck(draft: PageDraft | PageDraftV2, pageId = ""): PuckData {
  const d = draftV2(pageId, draft);
  return {
    root: { props: { page: d.page, header: d.header, footer: d.footer } },
    content: d.sections.map((s) => ({ type: "v2section", props: { id: `v2-${s.id}`, node: s } })),
  };
}

function allIds(n: Node, out: Set<string>): void {
  out.add(n.id);
  for (const c of n.children ?? []) allIds(c, out);
}

/** Fresh ids for a section that collides with ids already on the page (a duplicate, a library section dropped twice). */
function reId(n: Node, used: Set<string>, seed: string): Node {
  let i = 0;
  const walk = (x: Node): Node => {
    let id = nid(`${seed}/${i++}/${x.id}`);
    while (used.has(id)) id = nid(id + "x");
    used.add(id);
    return { ...x, id, ...(x.children ? { children: x.children.map(walk) } : {}) };
  };
  return walk(n);
}

export function fromPuck(data: PuckData): PageDraftV2 {
  const root = data.root?.props ?? {};
  const used = new Set<string>();
  for (const k of ["header", "footer"] as const) if (root[k]) allIds(root[k] as Node, used);
  const sections: Node[] = [];
  for (const item of data.content ?? []) {
    const node = item.props?.node as Node | undefined;
    if (!node || node.type !== "section") continue;
    const ids = new Set<string>();
    allIds(node, ids);
    const clash = [...ids].some((x) => used.has(x));
    const s = clash ? reId(node, used, item.props.id) : node;
    if (!clash) for (const x of ids) used.add(x);
    sections.push(s);
  }
  const out: PageDraftV2 = { schema: 2, sections };
  if (root.page && typeof root.page === "object") out.page = root.page as PageDraftV2["page"];
  if (root.header && typeof root.header === "object") out.header = root.header as Node;
  if (root.footer && typeof root.footer === "object") out.footer = root.footer as Node;
  return out;
}
