// Puck configuration of the spec 025 compatibility layer: every section of a page is a builder v2 section (one Puck
// component, `v2section`, edited by NodeEditor), and the section library (sites/src/library LIBRARY_V2) is offered as
// components to drag in (`lib_<key>`, the same item once dropped). The canvas shows the published renderer's own HTML
// for the section (previewSections) with the section's generated styles (nodeCss). No HTML / CSS / JS fields, except
// the custom code element, whose code only ever runs in a sandboxed frame on the separate code origin.

import { FieldLabel } from "@measured/puck";
import type { ReactNode } from "react";
import { useMemo } from "react";
import { LIBRARY_V2, nodeCss, previewSections } from "../../src/index.ts";
import type { Node, Page } from "../../src/index.ts";
import { STRINGS } from "./i18n.ts";
import type { UiLang } from "./i18n.ts";
import { currentPage, getState, useStore } from "./store.ts";
import { typed } from "./save.ts";
import { draftV2 } from "./convert.ts";
import { NodeEditor } from "./v2fields.tsx";

const labelled = (l: string, el: (p: never) => ReactNode) => (p: never) => <FieldLabel label={l} el="div">{el(p)}</FieldLabel>;

// ------------------------------------------------------------------------------------------------ canvas render
const cache = new Map<string, { html: string | null; css: string }>();

function SectionView({ node }: { node: Node | undefined }) {
  const bundle = useStore((s) => s.bundle);
  const lang = useStore((s) => s.lang);
  const pageId = useStore((s) => s.pageId);
  const ui = useStore((s) => s.ui);
  const out = useMemo(() => {
    if (!bundle || !node) return null;
    const page = currentPage() ?? bundle.pages[0];
    const key = JSON.stringify([node, lang, page?.slug, bundle.site.theme, bundle.site.extra_langs]);
    if (cache.has(key)) return cache.get(key)!;
    const mine = draftV2(page.id, typed.get(page.id) ?? page.draft);
    const one: Page = { slug: page.slug, kind: page.kind, title: page.title, draft: { ...mine, sections: [node] } };
    const pages = bundle.pages.map((p) => (p.id === page.id ? one : { slug: p.slug, kind: p.kind, title: p.title, draft: p.draft }));
    let html: string | null = null;
    try {
      html = previewSections(bundle.site, pages, bundle.data, page.slug, lang, {
        languages: bundle.languages, pageCodes: bundle.page_codes, rootDomain: bundle.site.root_domain,
      }).sections.find((x) => x.id === node.id)?.html ?? null;
    } catch {
      html = null;
    }
    const r = { html, css: nodeCss(node) };
    if (cache.size > 400) cache.clear();
    cache.set(key, r);
    return r;
  }, [bundle, lang, pageId, node]);
  if (!out?.html) return <div className="ed-empty-sec">{STRINGS[ui].noData}</div>;
  // The renderer escapes every text (SEC-016); this HTML is the published page's own markup, its CSS our generated rules.
  return <><style>{out.css}</style><div className="ed-sec" dangerouslySetInnerHTML={{ __html: out.html }} /></>;
}

export function buildConfig(ui: UiLang) {
  const field = {
    type: "custom", label: ui === "ar" ? "المحتوى" : "Content",
    render: labelled(ui === "ar" ? "المحتوى" : "Content", (p: never) => {
      const { value, onChange } = p as unknown as { value: Node | undefined; onChange: (n: Node) => void };
      return <NodeEditor value={value} onChange={onChange} />;
    }),
  };
  const render = ({ node }: { node?: Node }) => <SectionView node={node} />;
  const components: Record<string, unknown> = {
    v2section: { label: ui === "ar" ? "سكشن" : "Section", fields: { node: field }, defaultProps: {}, render },
  };
  for (const e of LIBRARY_V2) {
    components[`lib_${e.key}`] = { label: e.name[ui] ?? e.key, fields: { node: field }, defaultProps: { node: e.section }, render };
  }
  return {
    components,
    categories: {
      library: { title: ui === "ar" ? "مكتبة السكاشن" : "Section library", components: LIBRARY_V2.map((e) => `lib_${e.key}`) },
      page: { title: ui === "ar" ? "على الصفحة" : "On the page", components: ["v2section"], visible: false },
    },
    root: { fields: {}, render: ({ children }: { children: unknown }) => <>{children}</> },
  };
}

export const siteDefaultLang = () => getState().bundle?.site.default_lang ?? "ar";
