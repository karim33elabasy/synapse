// Clinical · whole-site and landing-page assembly: a multi-page site template (home + inner pages + privacy) built on
// `themeTemplate()`, an inner-page head, and landing-page templates (chrome: minimal). Library designs keep their
// library ids (the seed can reference the library row); a page's own sections get ids by page.
import type { Node, PageDraftV2 } from "../../catalog.ts";
import type { Item } from "../dsl.ts";
import type { Design, ThemeTemplate } from "../types.ts";
import type { PageTemplate } from "../index.ts";
import { col, ctas, d, designPrefix, eyebrow, h, lead, own, row, sec, T, withIds } from "../dsl.ts";
import { themeTemplate } from "../template.ts";
import { pic } from "./_pics.ts";
import { vh, vp } from "./_vert.ts";
import type { VMap } from "./_vert.ts";
import { tablet2 } from "./_tab.ts";

const THEME = "clinical" as const;
const ids = (xs: (Design | Item)[], prefix: string): Node[] => {
  const counter = { i: 0 };
  return xs.map((x) => tablet2("key" in x ? withIds((x as Design).section, designPrefix((x as Design).theme, (x as Design).key)) : withIds(x as Item, prefix, counter)));
};

/** The head of an inner page: eyebrow, H1 and lead at the start; a photo (or its plate) or the CTA pair at the end. */
export function pageHead(eb: [string, string], title: [string, string], intro: [string, string], photoId?: string | null, v: { title?: VMap; intro?: VMap; own?: boolean } = {}): Item {
  return sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 6, pb: 8 }), [
    // Fix round 4: with nothing at the end the head is one column (the row closes up), never an empty half.
    row(photoId === undefined || photoId === null ? "1" : "7-5", [
      col([eyebrow(eb[0], eb[1]), vh("h1", title, v.title), vp(intro, v.intro, d({ fs: "lg", maxw: 620 })), ...(photoId === undefined ? [] : [ctas()])], d({ gap: 5, valign: "end" })),
      ...(photoId === undefined || photoId === null ? [] : [col([v.own ? own(pic(photoId, { ar: "4:3", mask: "round", plate: "grid", phoneAr: "3:2" })) : pic(photoId, { ar: "4:3", mask: "round", plate: "grid", phoneAr: "3:2" })], d({ valign: "end" }))]),
    ], d({ gap: 10, valign: "end" }, undefined, { gap: 6 })),
  ]);
}

/** The header of every page of a Clinical site: utility bar, custom menu to the inner pages, WhatsApp, book. */
export const SITE_HEADER = {
  util: true, whatsapp: true, menu: "custom",
  items: [
    { label: T("الخدمات والأسعار", "Services & prices"), link: "/services" }, { label: T("الأطباء", "Doctors"), link: "/doctors" },
    { label: T("من نحن", "About"), link: "/about" }, { label: T("الفروع والتواصل", "Branches & contact"), link: "/contact" },
  ],
};

export interface PageSpec { slug: string; title: [string, string]; sections: (Design | Item)[] }

export function siteTemplate(o: { key: string; name: [string, string]; description: [string, string]; position: number; vertical?: string | null;
  home: (Design | Item)[]; pages: PageSpec[]; footer: [string, string]; header?: Record<string, unknown> }): ThemeTemplate {
  const t = themeTemplate({
    theme: THEME, key: o.key, name: o.name, description: o.description, position: o.position, sections: o.home,
    header: o.header ?? SITE_HEADER, footer: o.footer,
    footerOpts: { links: o.pages.map((pg) => ({ label: T(pg.title[0], pg.title[1]), link: "/" + pg.slug })) },
  });
  const inner = o.pages.map((pg, i) => ({
    slug: pg.slug, kind: "page" as const, title: T(pg.title[0], pg.title[1]),
    draft: { schema: 2, sections: ids(pg.sections, "s" + (i + 1).toString(36)), page: { seo_title: T(pg.title[0], pg.title[1]) } } as PageDraftV2,
  }));
  for (const s of t.pages[0].draft.sections) tablet2(s);
  t.pages.splice(1, 0, ...inner);
  if (o.vertical !== undefined) t.vertical = o.vertical;
  return t;
}

/** A landing page template (ad traffic): logo-only chrome, one goal, the phone action bar. */
export function landing(o: { key: string; name: [string, string]; description: [string, string]; slug: string; title: [string, string]; sections: (Design | Item)[]; page?: Record<string, unknown> }): PageTemplate {
  return {
    key: o.key, theme: THEME, kind: "landing", slug: o.slug, name: T(o.name[0], o.name[1]), description: T(o.description[0], o.description[1]),
    title: T(o.title[0], o.title[1]), keys: o.sections.filter((x): x is Design => "key" in x).map((x) => x.key),
    draft: { schema: 2, sections: ids(o.sections, "l"), page: { chrome: "minimal", seo_title: T(o.title[0], o.title[1]), ...(o.page ?? {}) } },
  };
}
