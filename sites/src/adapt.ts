// Thin-data adaptation of a whole site (fix round 2, critique N4 / fix #4): a clinic with one doctor gets no separate
// doctors page on the published site — its doctor block moves into About (when About has none), the menu and footer
// links to it go, and any other link to it lands on About's doctors block. The editor and its preview keep every page
// (the owner still edits them). Pure: page trees in, page trees out.

import type { Node, PageDraftV2 } from "./catalog.ts";
import type { SiteData } from "./types.ts";

type Obj = Record<string, unknown>;
const isObj = (v: unknown): v is Obj => !!v && typeof v === "object" && !Array.isArray(v);
interface P { slug: string; kind: string; draft: PageDraftV2 }

const DOCTORS_SLUGS = new Set(["doctors", "team", "doctor", "our-doctors"]);
const has = (n: Node | undefined, type: string): boolean => !!n && (n.type === type || (n.children ?? []).some((c) => has(c, type)));
const ANCHOR = /^[a-z][a-z0-9-]{0,30}$/;

/** Rewrites every `link` prop (and list items' `link`) that points at `from` to `to`; returns false for a menu item
 * that should go instead (`drop`). */
function relink(n: Node | undefined, from: string, to: string | null): Node | undefined {
  if (!n) return n;
  const p = (n.props ?? {}) as Obj;
  let props: Obj | null = null;
  const hit = (l: unknown) => typeof l === "string" && (l === from || l.startsWith(from + "#") || l === from + "/");
  if (hit(p.link)) (props ??= { ...p }).link = to ?? "/";
  for (const [k, v] of Object.entries(p)) {
    if (!Array.isArray(v) || !v.some((it) => isObj(it) && hit(it.link))) continue;
    // Menus and footer link lists drop the item; other lists (buttons) point at the new place.
    const isMenu = (n.type === "header" || n.type === "footer" || n.type === "menu") && (k === "items" || k === "links");
    (props ??= { ...p })[k] = isMenu ? v.filter((it) => !(isObj(it) && hit(it.link))) : v.map((it) => (isObj(it) && hit(it.link) ? { ...it, link: to ?? "/" } : it));
  }
  const kids = n.children?.map((c) => relink(c, from, to)!) ?? undefined;
  return { ...n, ...(props ? { props } : {}), ...(kids ? { children: kids } : {}) };
}

/**
 * The published site for the clinic's data: with fewer than two doctors, a page whose slug is a doctors page is left
 * out and its doctors block joins About. `publish` false (editor, preview, thumbnails) → unchanged.
 */
export function adaptPages<T extends P>(pages: T[], data: SiteData, publish: boolean): T[] {
  if (!publish || (data.doctors ?? []).length >= 2) return pages;
  const drop = pages.find((p) => p.slug && DOCTORS_SLUGS.has(p.slug) && p.kind !== "landing");
  if (!drop) return pages;
  const about = pages.find((p) => p.slug === "about");
  let target: string | null = about ? "/about#doctors" : "/";
  let out = pages.filter((p) => p !== drop);
  if (about) {
    const aboutHas = about.draft.sections.some((s) => has(s, "doctors") || has(s, "doctor"));
    if (!aboutHas) {
      // The first section of the doctors page that shows the doctor (not its page head, not a booking section).
      const blk = drop.draft.sections.find((s) => (has(s, "doctors") || has(s, "doctor")) && !has(s, "booking"));
      if (blk) {
        const moved = { ...blk, props: { ...(blk.props ?? {}), anchor: "doctors" } } as Node;
        const secs = [...about.draft.sections];
        // Before the closing band (the last section), else at the end.
        secs.splice(Math.max(1, secs.length - 1), 0, moved);
        out = out.map((p) => (p === about ? { ...p, draft: { ...p.draft, sections: secs } } : p));
      } else target = "/about";
    } else {
      const s = about.draft.sections.find((x) => has(x, "doctors") || has(x, "doctor"))!;
      const a = s.props?.anchor;
      target = typeof a === "string" && ANCHOR.test(a) ? `/about#${a}` : "/about";
    }
  }
  const from = "/" + drop.slug;
  return out.map((p) => ({
    ...p,
    draft: {
      ...p.draft,
      ...(p.draft.header ? { header: relink(p.draft.header as Node, from, null) } : {}),
      ...(p.draft.footer ? { footer: relink(p.draft.footer as Node, from, null) } : {}),
      sections: p.draft.sections.map((s) => relink(s, from, target)!),
    },
  }));
}
