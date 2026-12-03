// Atelier · authoring helpers of this folder: photo slots with the theme's own starter photos (`./photos.json`, merged into
// starter-photos.json by the integrator; shared keys still work), the WhatsApp-first CTA pair of ad landings, and the
// pages of the theme's whole-site template (ids as in template.ts: a library design keeps its library ids).
import type { StyleProps, Node, PageDraftV2 } from "../../catalog.ts";
import type { Stock } from "../../stock.ts";
import type { I18n, Page } from "../../types.ts";
import type { Item } from "../dsl.ts";
import type { Design } from "../types.ts";
import { btn, designPrefix, el, photo, T, withIds } from "../dsl.ts";
import own from "./photos.json" with { type: "json" };

interface Row { id: string; author: string; author_url: string; source_url: string; url: string; w: number; h: number; people: boolean; alt_ar: string; alt_en: string }
const OWN: Record<string, Row> = Object.fromEntries((own.photos as Row[]).map((x) => [x.id, x]));

type Opts = Parameters<typeof photo>[1];
/** A photo slot: a key of this theme's photos.json or of starter-photos.json, or `null` for the art plate only. */
export function pic(key: string | null, o: Opts = {}): Item {
  const r = key ? OWN[key] : undefined;
  if (!r) return photo(key, o);
  const st: Stock = { provider: "unsplash", id: r.id, url: r.url, author: r.author, author_url: r.author_url, source_url: r.source_url, w: r.w, h: r.h, ...(r.people ? { people: true } : {}) };
  const props: Record<string, unknown> = { stock: st, alt: o.alt ? T(o.alt[0], o.alt[1]) : T(r.alt_ar, r.alt_en), fit: "cover" };
  if (o.plate) props.plate = o.plate;
  if (o.letter) props.letter = T(o.letter, o.letter);
  const desk: StyleProps = { ...(o.ar ? { ar: o.ar } : {}), ...(o.mask ? { mask: o.mask } : {}), ...(o.treat ? { treat: o.treat } : {}) };
  return el("image", props, { desktop: desk, ...(o.phoneAr ? { phone: { ar: o.phoneAr } } : {}), ...(o.cls ? { cls: o.cls } : {}) });
}

/** Ad landings: WhatsApp is the filled button, booking the outline one (falls back to call / book without WhatsApp). */
export const waFirst = (ar = "كلّمنا واتساب", en = "WhatsApp us", second: [string, string] = ["احجز موعد", "Book a visit"]) =>
  el("buttons", { items: [btn(ar, en, "@whatsapp", "whatsapp_fill"), btn(second[0], second[1], "@book", "outline")], fallback: true });

/** One page of the whole-site template: library designs keep their ids, the page's own sections get `s…`. */
export function sitePage(slug: string, title: [string, string], seo: [string, string], sections: (Design | Item)[]): Page {
  const counter = { i: 0 };
  const draft: PageDraftV2 = {
    schema: 2,
    sections: sections.map((x) => "key" in x ? withIds((x as Design).section, designPrefix((x as Design).theme, (x as Design).key)) : withIds(x as Item, "s", counter)) as Node[],
    page: { seo_title: T(title[0], title[1]), seo_desc: T(seo[0], seo[1]) },
  };
  return { slug, kind: "page", title: T(title[0], title[1]), draft: tablet(draft) } as unknown as Page;
}

/** An ad landing page template of this theme (art-direction § 5): no main nav, one goal, the action bar on phone. */
export interface Landing {
  key: string; name: I18n; description: I18n; kind: "landing"; slug: string; title: I18n; theme: "atelier"; keys: string[]; draft: PageDraftV2;
}
export function landing(o: { key: string; slug: string; name: [string, string]; description: [string, string]; title: [string, string]; seo: [string, string]; sections: (Design | Item)[]; page?: Record<string, unknown> }): Landing {
  const p = sitePage(o.slug, o.title, o.seo, o.sections) as unknown as { draft: PageDraftV2 };
  return {
    key: o.key, name: T(o.name[0], o.name[1]), description: T(o.description[0], o.description[1]), kind: "landing", slug: o.slug,
    title: T(o.title[0], o.title[1]), theme: "atelier", keys: o.sections.filter((x) => "key" in x).map((x) => (x as Design).key),
    draft: { ...p.draft, page: { ...p.draft.page, chrome: "minimal", ...(o.page ?? {}) } },
  };
}

// ------------------------------------------------------------------------------------------------ tablet pass
// Owner rule: phone, tablet AND desktop. The core stacks every two-column row below 820 px, so at 768 a photo beside
// text became one stretched column with a full-width portrait picture. This pass (idempotent, only where a design did
// not set its own tablet style) keeps a balanced photo (+ its overlapping callout) | text row side by side on tablet (`stack: false`, a tighter gap)
// and stacks it again on phone; and a tall picture that does stack on tablet takes a 3:2 crop there instead of 4:5.
const KEEP = new Set(["7-5", "5-7", "6-6", "1-1"]);
const MEDIA = new Set(["image", "doctor"]);
const TALL = new Set(["4:5", "3:4", "9:16"]);
type TN = { type?: string; props?: Record<string, unknown>; style?: Record<string, Record<string, unknown>>; children?: TN[] };
export function tablet<X>(root: X): X {
  const kept = new Set<TN>();
  const walk = (v: unknown): void => {
    if (Array.isArray(v)) { v.forEach(walk); return; }
    if (!v || typeof v !== "object") return;
    const n = v as TN;
    if (n.type === "row" && KEEP.has(String(n.props?.layout)) && (n.children ?? []).some((c) => (c.children ?? []).some((x) => MEDIA.has(String(x.type))) && (c.children ?? []).every((x) => MEDIA.has(String(x.type)) || x.type === "callout"))) {
      const st = (n.style ??= {});
      const t = (st.tablet ??= {}), ph = (st.phone ??= {});
      if (t.stack === undefined) t.stack = false;
      if (ph.stack === undefined) ph.stack = true;
      const g = Number(st.desktop?.gap ?? 0);
      if (t.gap === undefined && g > 7) t.gap = 7;
      for (const c of n.children ?? []) for (const x of c.children ?? []) kept.add(x);
    }
    if (n.type === "image" && !kept.has(n) && TALL.has(String(n.style?.desktop?.ar)) && !n.style?.tablet) {
      (n.style ??= {}).tablet = { ar: "3:2" };
    }
    for (const x of Object.values(n)) if (x && typeof x === "object") walk(x);
  };
  walk(root);
  return root;
}
